#!/bin/bash
this_script_path=`realpath $0`
this_script_name=`basename $this_script_path`
this_script_dir=`dirname $this_script_path`
. ${this_script_dir}/env.sh
echo Script dir is ${this_script_dir}

mix escript.install hex protobuf --force
asdf reshim

HEX_HTTP_CONCURRENCY=1 HEX_HTTP_TIMEOUT=120 MIX_ENV=test mix deps.get
MIX_ENV=test mix compile
