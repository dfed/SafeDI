#!/bin/bash
S=/tmp/claude-0/-home-user/45c1132a-08a5-5144-89d6-8b793b029698/scratchpad; E=$S/erased
export ON_TOOL=/home/user/vh-row48/.build/release/SafeDITool OFF_TOOL=/home/user/vh-older245/SafeDITool RUN_DIR=$E/ovr-r48 RUNNER=$E/run-any-stamp2.sh
O=$E/ovr-r48-out; mkdir -p $RUN_DIR $O; rm -f $O/*.txt
bash $E/ovr/batch-stamp.sh gen3 0 249 wec $O/gen3.txt
bash $E/ovr/batch-stamp.sh gen3 250 499 mwec $O/gen3.txt
bash $E/ovr/batch-stamp.sh gen2 0 499 mv $O/gen2.txt
echo ALL DONE >> $O/gen2.txt
