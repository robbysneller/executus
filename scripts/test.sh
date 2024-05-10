#!/bin/bash
this_script_path=`realpath $0`
this_script_name=`basename $this_script_path`
this_script_dir=`dirname $this_script_path`
echo $this_script_path
find . \( \( -name deps -o -name .git -prune \) \) -o -print
. ${this_script_dir}/env.sh

MIX_ENV=test mix test