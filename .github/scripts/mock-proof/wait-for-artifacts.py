#!/usr/bin/env python3
"""Usage: wait-for-artifacts.py MINUTES NAME…

Waits until every NAME is an artifact of this workflow run, asking GitHub's API every 30 seconds, for at most MINUTES.
Reads GITHUB_API_URL, GITHUB_REPOSITORY, GITHUB_RUN_ID and GH_TOKEN (a token with `actions: read`). A shard of
graph-fuzzer.yml's `mock_proof` does not need the job that builds its tools, so that it never waits for a tool already
built; it waits here only when the tool jobs started late, as they can when runners are queued. Exits 1, naming the
artifacts still missing, when the time runs out.
"""
import json
import os
import sys
import time
import urllib.request


def artifact_names():
    url = f"{os.environ['GITHUB_API_URL']}/repos/{os.environ['GITHUB_REPOSITORY']}/actions/runs/{os.environ['GITHUB_RUN_ID']}/artifacts?per_page=100"
    names = set()
    page = 1
    while True:
        request = urllib.request.Request(f'{url}&page={page}', headers={
            'Accept': 'application/vnd.github+json',
            'Authorization': f"Bearer {os.environ['GH_TOKEN']}",
            'X-GitHub-Api-Version': '2022-11-28',
        })
        with urllib.request.urlopen(request, timeout=30) as response:
            listing = json.load(response)
        artifacts = listing.get('artifacts', [])
        names |= {artifact['name'] for artifact in artifacts if not artifact.get('expired')}
        if len(artifacts) < 100:
            return names
        page += 1


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__.split('\n')[0])
    deadline = time.monotonic() + float(sys.argv[1]) * 60
    wanted = set(sys.argv[2:])
    started = time.monotonic()
    while True:
        try:
            missing = wanted - artifact_names()
        except OSError as error:
            print(f'Listing the run’s artifacts failed, trying again: {error}')
            missing = wanted
        if not missing:
            print(f'Every artifact is there after {int(time.monotonic() - started)} seconds: {", ".join(sorted(wanted))}.')
            return 0
        if time.monotonic() >= deadline:
            print(f"::error::After {sys.argv[1]} minutes this run has no artifact {', '.join(sorted(missing))}: the job that uploads it did not finish in time.")
            return 1
        time.sleep(30)


if __name__ == '__main__':
    sys.exit(main())
