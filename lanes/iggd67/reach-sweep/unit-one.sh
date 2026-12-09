rel=$1; W=/root/reach-work/fcu/$(echo "$rel" | md5sum | cut -c1-16)
python3 -I /root/reach-fc-unit-one.py "/root/vh1-unit/$rel" /root/reach-fc-tool/SafeDITool "$W" "$rel"
