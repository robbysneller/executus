#!/bin/bash
this_script_path=`realpath $0`
this_script_name=`basename $this_script_path`
this_script_dir=`dirname $this_script_path`
. ${this_script_dir}/env.sh

MIX_ENV=test mix credo --all
credo_status=$?
BREAKER=`git log -n 1 --format=%an`

if [ ${credo_status} -eq 0 ]
then
  exit 0
elif [ ${credo_status} -eq 1 ]
then
  string="espeak \"Credo is broken in ${CI_PROJECT_NAME}. I will let this consistency issue slide for now, ${BREAKER}.\""
  echo $string
  ssh pi@ci-pi.local -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -n "${string}"
  sleep 10
  exit 0
elif [ ${credo_status} -eq 2 ]
then
  string="espeak \"Credo is broken in ${CI_PROJECT_NAME}. I will let this design issue slide for now, ${BREAKER}, but you really should fix it soon.\""
  echo $string
  ssh pi@ci-pi.local -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -n "${string}"
  sleep 10
  exit 0
else
  string="espeak \"Credo is broken in ${CI_PROJECT_NAME}. This pipeline has failed and you should put out your dumpster fire, ${BREAKER}\""
  echo $string
  ssh pi@ci-pi.local -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -n "${string}"
  sleep 10
  exit ${credo_status}
fi
