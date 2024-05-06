#!/bin/bash
this_script_path=`realpath $0`
this_script_name=`basename $this_script_path`
this_script_dir=`dirname $this_script_path`
. ${this_script_dir}/env.sh

BREAKER=`git log -n 1 --format=%an`

string="espeak \"${CI_PROJECT_NAME} is broken by $BREAKER\""
echo $string
ssh pi@ci-pi.local -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -n "${string}"
sleep 10

#assumes running from the base dir
string="play ~/fail-trombone-02.wav > /dev/null 2>&1"
ssh pi@ci-pi.local -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -n "${string}"
sleep 5
