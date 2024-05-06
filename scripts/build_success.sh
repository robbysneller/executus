#!/bin/bash
this_script_path=`realpath $0`
this_script_name=`basename $this_script_path`
this_script_dir=`dirname $this_script_path`
. ${this_script_dir}/env.sh

string="play ~/trumpet_2.wav > /dev/null 2>&1"
ssh pi@ci-pi.local -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -n "${string}"
sleep 5
