"""Starlark rule and macro for integrating SafeDI into a Bazel build.

Most modules declare a `safedi_swift_library`, which takes the
attributes of a `swift_library` and declares two targets from them:

  - `<name>_safedi`, a `safedi_compile` target that runs SafeDITool.
  - `<name>`, a `swift_library` that compiles `srcs` together with the
    code SafeDITool generated.

Both targets receive the same `srcs`, `defines`, and `copts`, so the
compilation conditions SafeDITool scans with always match the ones
the compiler uses. Modules that need something the macro does not
offer can declare `safedi_compile` and `swift_library` by hand.

`safedi_compile(srcs, deps)` runs `SafeDITool generate
--combined-output --module-info-output` once per module and produces
two artifacts:

  - `<rule>.swift` — every dependency-tree, mock, and mock
    configuration body SafeDITool would emit, concatenated into a
    single declared output. Bazel requires rule outputs to be known
    at analysis time, and the combined-output mode lets SafeDITool's
    output set (which depends on source contents) resolve to a
    single statically-known file. Add `[":<rule>"]` to a downstream
    `swift_library.srcs` to compile the generated code.

  - `<rule>.safedi` — the module-info artifact. A module that depends
    on this one lists this rule's label in its own `safedi_compile`'s
    `deps` (or `safedi_swift_library`'s `safedi_deps`) to reach
    `@Instantiable` types declared in this module without re-parsing
    the sources. A module lists the modules it depends on directly.
    The rule collects the rest of the modules beneath them in
    `SafeDIInfo.transitive_module_infos`, as rules_swift collects
    `SwiftInfo.transitive_modules`. SafeDITool reads one of those only
    in a module that declares a root or a type with `generateDependencyTree: true`, and only when it
    declares a type the module's dependency trees need, so a mock
    builds a deeper type only if a tree of its module uses that module
    or the module is listed. The artifact also carries what a type with `generateDependencyTree: true` or `generateMock: .public` in a module this one depends on needs, so a module is
    never listed only for such a type of another module. The
    SafeDI manual's "Which modules to list" says more.
    A module no SafeDI module depends on, such as an app, sets
    `is_depended_upon = False` and writes no `.safedi`.

This rule mirrors the Tuist plugin's `SafeDI.preCompileScript`
helper, which writes the same two artifacts in one invocation. Doing
both in one action is more efficient than splitting them across two
rules — every leaf-with-mocks or producer-with-mocks would otherwise
invoke SafeDITool twice on the same sources.

## Which SafeDITool the rule runs

The rule takes SafeDITool from the `@safedi//bazel:safeditool_toolchain_type`
toolchain. A SafeDI release from the Bazel Central Registry registers a
toolchain for each prebuilt SafeDITool binary the release uploads (macOS
arm64 and x86_64, Linux x86_64 and arm64), so a build runs the release's
binary for its execution platform: the binary the SwiftPM plugin and the
Tuist plugin run. Bazel downloads it from the release's GitHub assets the
first time a build needs it and checks it against the sha256 the
release's source archive records. The rule runs
`@safedi//Sources/SafeDITool:SafeDITool`, built from source, instead:

  - when `--@safedi//bazel:prefer_prebuilt_safeditool=false` is set, for
    example with `common --@safedi//bazel:prefer_prebuilt_safeditool=false`
    in `.bazelrc`;
  - on an execution platform no prebuilt binary runs on;
  - always, when SafeDI comes from a checkout of its repository rather
    than a release (`local_path_override`, `git_override`, or
    `archive_override` of a GitHub archive), so the rule never runs a
    binary older than itself. See `bazel/extensions.bzl`.

`bazel run @safedi//:SafeDITool -- <arguments>` runs the same
SafeDITool, for `query needs` or `dump` over this rule's `.safedi` files.
Registering another toolchain of this type is not supported.

## Conditional compilation

SafeDITool scans only the `#if` clauses that are active for the
build. `safedi_compile` reports these conditions:

  - `DEBUG`, whenever Bazel's compilation mode is `dbg` or
    `fastbuild`, matching the `-DDEBUG` rules_swift passes to swiftc
    in those modes.
  - `NDEBUG`, whenever Bazel's compilation mode is `opt`, matching
    the `-DNDEBUG` rules_swift passes to swiftc in that mode.
  - `defines`, and every `-D` flag in `copts`, which must match the
    wrapped `swift_library`'s attributes of the same names.
    `safedi_swift_library` passes both targets the same values. The
    library cannot be read here (its `srcs` include this rule's
    output, so depending on it would be a cycle), so a hand-wired
    `safedi_compile` has to repeat them.
  - Every `-D` flag passed to rules_swift's
    `--@rules_swift//swift:copt` command-line flag, which rules_swift
    passes to every Swift compilation in the target configuration
    (`--@rules_swift//swift:exec_copt` in the exec configuration).

A bare condition none of these sources reports is inactive. That
includes `defines` propagated from a dependency, rules_swift's
`--@rules_swift//swift:per_module_swiftcopt`, and copts set on a
custom Swift toolchain. The generated code asserts every decision a
condition made, so a condition the build defines but the rule does not
report fails the build with a message naming it.

## Modules and packages

`safedi_compile` tells SafeDITool the name of the Swift module that
compiles its output (`module_name`, which is required) and that
module's package (`package_name`, which the compiler receives as
`-package-name`). SafeDITool records them in the `.safedi` artifact,
so a consumer knows which module and package declare each
`@Instantiable` type, and records the module each `deps` entry's
`.safedi` names as one of the module's dependencies, along with the
modules beneath them that a module that declares a root or a type with `generateDependencyTree: true`
reads.
`safedi_swift_library` passes the module name its `swift_library`
compiles: the `module_name` attribute, or the name rules_swift derives
from the library's label. Give `safedi_swift_library` a `package_name`
to compile the library with `-package-name`, which `package`
declarations need.

## Unsupported SafeDI features

- `#SafeDIConfiguration(additionalDirectoriesToInclude:)` is **not
  supported**. SafeDITool reads those paths at runtime to scan for
  additional source files, but Bazel's hermetic sandbox only exposes
  files declared as action inputs. List every Swift source you want
  SafeDITool to see directly in `srcs`.
"""

load("@bazel_skylib//rules:common_settings.bzl", "BuildSettingInfo")
load("@build_bazel_rules_swift//swift:module_name.bzl", "derive_swift_module_name")
load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library")

# The toolchains that hand `safedi_compile` the SafeDITool it runs.
_SAFEDITOOL_TOOLCHAIN_TYPE = Label("//bazel:safeditool_toolchain_type")

SafeDIInfo = provider(
    doc = "Module info artifact (`.safedi`) emitted by `safedi_compile`.",
    fields = {
        "module_info": """The `.safedi` file describing this module's
@Instantiable surface, or `None` for a module that sets
`is_depended_upon = False`, which no module may list.""",
        "transitive_module_infos": """A depset of this module's `.safedi`
file and that of every module beneath it, collected through `deps` as
rules_swift collects `SwiftInfo.transitive_modules`.""",
        "transitive_module_types": """A depset of the index of declared
types beside each file of `transitive_module_infos` (`<name>.safedi_types`),
which a module above reads in place of the `.safedi` to choose which
modules beneath it to read.""",
        "transitive_module_projections": """A depset of the projection beside
each file of `transitive_module_infos` (`<name>.safedi_projection`): what
another module can name of that module's declarations, which a module above
reads in place of the `.safedi` of a module its dependencies' views refer to,
so that, where the modules above it declare seams too, an edit to an internal
declaration reruns no module above the next.""",
    },
)

# Flags whose next argument belongs to another tool, so a `-D` there is
# not a Swift compilation condition.
_FLAGS_FORWARDING_NEXT_ARGUMENT = [
    "-Xcc",
    "-Xclang-linker",
    "-Xlinker",
    "-Xllvm",
]

def _write_csv(ctx, name, files):
    """Write a CSV of execution-root-relative paths the tool can consume."""
    csv = ctx.actions.declare_file(name)
    ctx.actions.write(
        output = csv,
        content = ",".join([f.path for f in files]),
    )
    return csv

def _compilation_conditions_from_copts(copts):
    """Returns the conditions that `-D` flags in `copts` define for swiftc."""
    conditions = []
    flag_expecting_condition = None
    for copt in copts:
        if flag_expecting_condition == "-D":
            conditions.append(copt)
            flag_expecting_condition = None
        elif flag_expecting_condition != None:
            flag_expecting_condition = None
        elif copt == "-D" or copt in _FLAGS_FORWARDING_NEXT_ARGUMENT:
            flag_expecting_condition = copt
        elif copt.startswith("-D"):
            conditions.append(copt[len("-D"):])
    return conditions

def _safedi_compile_impl(ctx):
    for dependency in ctx.attr.deps:
        if dependency[SafeDIInfo].module_info == None:
            fail(("%s lists %s, which sets `is_depended_upon = False` and so " +
                  "writes no `.safedi` for a module to read. Remove " +
                  "`is_depended_upon = False` from %s, or remove it from " +
                  "this module's `safedi_deps`.") % (ctx.label, dependency.label, dependency.label))

    # A module nothing depends on, such as an app, writes no `.safedi`:
    # no module reads it, and writing it is a large part of a top
    # module's run.
    module_info = ctx.actions.declare_file(ctx.label.name + ".safedi") if ctx.attr.is_depended_upon else None

    # The index of the types the module declares, beside its `.safedi`,
    # which SafeDITool finds at the `.safedi`'s path followed by `_types`.
    # Most edits change the `.safedi` and not the index, so a module
    # above that read only the index does not rerun.
    module_types = ctx.actions.declare_file(ctx.label.name + ".safedi_types") if module_info else None
    module_projection = ctx.actions.declare_file(ctx.label.name + ".safedi_projection") if module_info else None

    combined = ctx.actions.declare_file(ctx.label.name + ".swift")

    # The files `--split-combined-output-mocks` spreads the mocks over,
    # named as SafeDITool names them: the combined file's name with
    # `_Mocks1` … `_Mocks32` before `.swift`. SafeDITool always writes 32
    # (`MockFileDistribution.fileCount`), so the rule can declare them
    # before it runs.
    mock_files = [
        ctx.actions.declare_file("%s_Mocks%d.swift" % (ctx.label.name, index))
        for index in range(1, 33)
    ] if ctx.attr.split_mocks else []

    # The `.safedi` files beneath this module that the run did not open,
    # which Bazel's local action cache then leaves out of the action's key,
    # so an edit beneath reruns only the actions that read what changed.
    unused_inputs = ctx.actions.declare_file(ctx.label.name + "_unused_inputs.txt")
    input_csv = _write_csv(ctx, ctx.label.name + "_sources.csv", ctx.files.srcs)

    dependency_module_info_files = [
        dependency[SafeDIInfo].module_info
        for dependency in ctx.attr.deps
    ]
    module_infos_of_dependencies = [
        dependency[SafeDIInfo].transitive_module_infos
        for dependency in ctx.attr.deps
    ]
    module_types_of_dependencies = [
        dependency[SafeDIInfo].transitive_module_types
        for dependency in ctx.attr.deps
    ]
    module_projections_of_dependencies = [
        dependency[SafeDIInfo].transitive_module_projections
        for dependency in ctx.attr.deps
    ]

    # Every module beneath this one, whichever of them `deps` lists. Which
    # of them SafeDITool reads depends on this module's sources, which
    # analysis cannot see, so every action gets them all as inputs, and
    # the run lists those it did not open in `unused_inputs`.
    module_infos_beneath = depset(transitive = module_infos_of_dependencies)
    module_types_beneath = depset(transitive = module_types_of_dependencies)
    module_projections_beneath = depset(transitive = module_projections_of_dependencies)

    arguments = [
        input_csv.path,
        "--combined-output",
        combined.path,
        # rules_swift hands swiftc the same execution-root-relative paths
        # this rule writes to the CSV, so `generate` prints the paths of its
        # own diagnostics as the CSV spells them, as swiftc prints its own.
        "--compiler-receives-input-paths-unchanged",
        # Every action is given the `.safedi` of every module beneath it
        # (`module_infos_beneath`), so a view can name the modules it
        # carries instead of copying their declarations: each reader finds
        # them in the modules' own files.
        "--module-info-views-refer-to-modules",
        "--unused-inputs-list-output",
        unused_inputs.path,
        # A cached action prints its warnings again without running, and a
        # `.safedi` holds no line or column, so a line moved beneath this
        # module reruns nothing here: a warning about another module's
        # declaration prints its file and message, never a line that may
        # have moved. An error fails the action, which Bazel never caches.
        "--warnings-may-be-replayed-from-cache",
    ]
    if module_info:
        arguments += ["--module-info-output", module_info.path, "--module-types-output", module_types.path, "--module-projection-output", module_projection.path]
    if mock_files:
        arguments.append("--split-combined-output-mocks")

    # rules_swift applies `copt` in the target configuration and
    # `exec_copt` in the exec configuration, telling them apart by the
    # output directory in the same way.
    if "-exec-" in ctx.bin_dir.path:
        command_line_copts = ctx.attr._swift_exec_copts[BuildSettingInfo].value
    else:
        command_line_copts = ctx.attr._swift_copts[BuildSettingInfo].value

    # `swift_library` expands Make variables in `copts`, so a `-D` flag
    # can name a value set with `--define`. Only the conditions are
    # expanded: other copts may use `$(location …)`, which needs the
    # library's `swiftc_inputs`.
    target_copt_conditions = [
        ctx.expand_make_variables("copts", condition, {})
        for condition in _compilation_conditions_from_copts(ctx.attr.copts)
    ]

    active_compilation_conditions = list(ctx.attr.defines)
    active_compilation_conditions += target_copt_conditions
    active_compilation_conditions += _compilation_conditions_from_copts(command_line_copts)
    compilation_mode = ctx.var.get("COMPILATION_MODE")
    if compilation_mode in ("dbg", "fastbuild"):
        active_compilation_conditions.append("DEBUG")
    elif compilation_mode == "opt":
        active_compilation_conditions.append("NDEBUG")
    if active_compilation_conditions:
        arguments += ["--active-compilation-conditions"] + active_compilation_conditions

    # The module and package that declare this module's `@Instantiable`
    # types, which SafeDITool records in the `.safedi` artifact.
    arguments += ["--module-name", ctx.attr.module_name]
    if ctx.attr.package_name:
        arguments += ["--package-name", ctx.attr.package_name]
    extra_inputs = []
    if dependency_module_info_files:
        dependency_csv = _write_csv(
            ctx,
            ctx.label.name + "_dep_module_infos.csv",
            dependency_module_info_files,
        )
        arguments += ["--dependent-module-info-file-path", dependency_csv.path]
        extra_inputs = [dependency_csv]

        # An `Args` object, so that analysis never flattens the depset:
        # flattening it per target would be quadratic in the module graph.
        module_infos_beneath_paths = ctx.actions.args()
        module_infos_beneath_paths.set_param_file_format("multiline")
        module_infos_beneath_paths.add_joined(module_infos_beneath, join_with = ",")
        module_infos_beneath_csv = ctx.actions.declare_file(ctx.label.name + "_transitive_module_infos.csv")
        ctx.actions.write(output = module_infos_beneath_csv, content = module_infos_beneath_paths)
        arguments += ["--transitive-module-info-file-path", module_infos_beneath_csv.path]
        extra_inputs.append(module_infos_beneath_csv)

        # Every module beneath has its index beside its `.safedi`: the run
        # chooses from the indices which `.safedi` files to open, and lists
        # every file it did not open, indices included, in `unused_inputs`.
        arguments.append("--module-types-beside-module-info")

        # Every module beneath has its projection beside its `.safedi`: a
        # module the views refer to is read from its projection, and its
        # `.safedi` is opened only when the run needs what the projection
        # leaves out, so it is listed in `unused_inputs` otherwise.
        arguments.append("--module-projections-beside-module-info")

    ctx.actions.run(
        executable = ctx.toolchains[_SAFEDITOOL_TOOLCHAIN_TYPE].safeditool,
        toolchain = _SAFEDITOOL_TOOLCHAIN_TYPE,
        inputs = depset(ctx.files.srcs + [input_csv] + extra_inputs, transitive = [module_infos_beneath, module_types_beneath, module_projections_beneath]),
        outputs = [combined, unused_inputs] + mock_files + ([module_info, module_types, module_projection] if module_info else []),
        unused_inputs_list = unused_inputs,
        arguments = arguments,
        mnemonic = "SafeDI",
        progress_message = "SafeDI compile for %{label}",
    )

    return [
        # `.swift` is the rule's default output — `[":<rule>"]` in a
        # downstream `swift_library.srcs` resolves to the generated
        # source. The `.safedi` rides through `SafeDIInfo` so other
        # `safedi_compile` rules can list this label in `deps`.
        DefaultInfo(files = depset([combined] + mock_files)),
        SafeDIInfo(
            module_info = module_info,
            transitive_module_infos = depset([module_info] if module_info else [], transitive = module_infos_of_dependencies),
            transitive_module_types = depset([module_types] if module_types else [], transitive = module_types_of_dependencies),
            transitive_module_projections = depset([module_projection] if module_projection else [], transitive = module_projections_of_dependencies),
        ),
    ]

safedi_compile = rule(
    implementation = _safedi_compile_impl,
    doc = """Run SafeDITool against a module and emit both the
combined dependency-tree / mock Swift source and the `.safedi`
module-info artifact in a single action.

Prefer `safedi_swift_library`, which declares this target and the
`swift_library` that compiles its output from one set of attributes.""",
    attrs = {
        "srcs": attr.label_list(
            allow_files = [".swift"],
            mandatory = True,
            doc = "Swift sources in this module.",
        ),
        "deps": attr.label_list(
            providers = [SafeDIInfo],
            default = [],
            doc = """The `safedi_compile` labels of the modules this
module depends on directly, whose `.safedi` module-info artifacts this
rule consumes for cross-module `@Instantiable` type resolution. A module
that declares a root or a type with `generateDependencyTree: true` also reads the modules beneath them
that its dependency trees need, which the rule collects. A module also
lists each deeper module whose types the mocks SafeDI generates for it
should build and no dependency tree of the module uses. Each
`.safedi` carries what a type with `generateDependencyTree: true` or `generateMock: .public` in a module it depends on
needs, so a module is never listed only for such a type of another module. The SafeDI manual's "Which modules to list" says more.""",
        ),
        "defines": attr.string_list(
            default = [],
            doc = """Compilation conditions active for this module,
matching the wrapped `swift_library.defines`. `DEBUG` is added
automatically in the `dbg` and `fastbuild` compilation modes, and
`NDEBUG` in the `opt` compilation mode.""",
        ),
        "copts": attr.string_list(
            default = [],
            doc = """Swift compiler options matching the wrapped
`swift_library.copts`. Each `-D` flag among them reports a compilation
condition; other options are ignored.""",
        ),
        "module_name": attr.string(
            mandatory = True,
            doc = """The name of the Swift module that compiles this
rule's output: the wrapped `swift_library`'s `module_name`, or the
name rules_swift derives from that library's label.
`safedi_swift_library` passes it. SafeDITool records it in the
`.safedi` artifact, which names the module that declares its
`@Instantiable` types and the modules it depends on.""",
        ),
        "package_name": attr.string(
            default = "",
            doc = """The `package_name` of the wrapped `swift_library`,
which the compiler receives as `-package-name`. Leave it empty when
the library has none.""",
        ),
        "is_depended_upon": attr.bool(
            default = True,
            doc = """Whether another module lists this one in its `deps`.
Set it to `False` only on a module no SafeDI module depends on, such as
an app: the rule then writes no `.safedi`, which saves the time a top
module spends writing what its dependencies' files carry, and a module
that lists this one fails analysis with an error naming this attribute.""",
        ),
        "split_mocks": attr.bool(
            default = False,
            doc = """Whether to spread the generated mocks over 32 files,
so that an edit recompiles only the files whose mocks it changed. When
set, the generated file holds the dependency trees, and the mocks go to
`<name>_Mocks1.swift` … `<name>_Mocks32.swift`, each whole into the file
its type's name picks.""",
        ),
        "_swift_copts": attr.label(
            default = Label("@build_bazel_rules_swift//swift:copt"),
            providers = [BuildSettingInfo],
        ),
        "_swift_exec_copts": attr.label(
            default = Label("@build_bazel_rules_swift//swift:exec_copt"),
            providers = [BuildSettingInfo],
        ),
    },
    toolchains = [_SAFEDITOOL_TOOLCHAIN_TYPE],
)

def safedi_swift_library(
        name,
        srcs,
        safedi_deps = [],
        defines = [],
        copts = [],
        package_name = None,
        is_depended_upon = True,
        split_mocks = False,
        tags = None,
        testonly = None,
        visibility = None,
        target_compatible_with = None,
        **kwargs):
    """Declares a `swift_library` that compiles the code SafeDI generates for it.

    Declares two targets:

      - `<name>_safedi`, a `safedi_compile` target that runs SafeDITool
        over `srcs`. Other modules list it in their `safedi_deps`.
      - `<name>`, a `swift_library` that compiles `srcs` together with
        `<name>_safedi`'s generated source.

    Both targets receive the same `srcs`, `defines`, and `copts`, so
    SafeDITool scans the `#if` clauses the compiler compiles.

    Args:
        name: The name of the `swift_library`.
        srcs: Swift sources in this module.
        safedi_deps: The `<name>_safedi` (or `safedi_compile`) labels of
            the modules this module depends on directly. A module that
            declares a root or a type with `generateDependencyTree: true` also reads the modules beneath
            them that its dependency trees need, which the rule
            collects. A module also lists each deeper module whose
            types the mocks SafeDI generates for it should build and
            no dependency tree of the module uses. Each module's `.safedi`
            carries what a type with `generateDependencyTree: true` or `generateMock: .public` in a module it depends on
            needs, so a module is never listed only for such a type of another module. The SafeDI manual's "Which modules to
            list" says more. List the libraries themselves in `deps`.
        defines: Passed to both targets.
        copts: Passed to both targets. `safedi_compile` reads only the
            `-D` flags.
        package_name: The package the `swift_library` belongs to, which
            the compiler receives as `-package-name` and which
            `package` declarations need. Passed to both targets.
        is_depended_upon: Whether another module lists `<name>_safedi`
            in its `safedi_deps`. Set it to False only on a module no
            SafeDI module depends on, such as an app: SafeDI then writes
            no `.safedi` for it, and a module that lists it fails
            analysis with an error naming this argument.
        split_mocks: Whether to spread the generated mocks over 32
            files, so that an edit recompiles only the files whose mocks
            it changed. False, the default, keeps them in the one
            generated file.
        tags: Passed to both targets.
        testonly: Passed to both targets.
        visibility: Passed to both targets, because a module that
            depends on this library also depends on `<name>_safedi`.
        target_compatible_with: Passed to both targets.
        **kwargs: Passed to the `swift_library`. `safedi_compile` also
            reads its `module_name`.
    """
    safedi_name = name + "_safedi"
    safedi_compile(
        name = safedi_name,
        srcs = srcs,
        deps = safedi_deps,
        defines = defines,
        copts = copts,
        # The module the `swift_library` below compiles, named as
        # rules_swift names it.
        module_name = kwargs.get("module_name") or derive_swift_module_name(native.package_name(), name),
        package_name = package_name,
        is_depended_upon = is_depended_upon,
        split_mocks = split_mocks,
        tags = tags,
        testonly = testonly,
        visibility = visibility,
        target_compatible_with = target_compatible_with,
    )
    swift_library(
        name = name,
        srcs = srcs + [":" + safedi_name],
        defines = defines,
        copts = copts,
        package_name = package_name,
        tags = tags,
        testonly = testonly,
        visibility = visibility,
        target_compatible_with = target_compatible_with,
        **kwargs
    )
