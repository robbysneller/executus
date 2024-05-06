#!/bin/bash
this_script_path=`realpath $0`
this_script_name=`basename $this_script_path`
this_script_dir=`dirname $this_script_path`
projroot=`realpath ${scriptdir}/../`

export app_name=executus
export appuser=executus
export service_name=executus
export appdir=/home/${appuser}

CI_PROJECT_NAME=${CI_PROJECT_NAME:-"Insert project name"}

old_wd=`pwd`
cd ${projroot}
export version=`git describe | sed -e 's/^[a-z,A-Z]*//g'`
cd ${old_wd}

. $HOME/.asdf/asdf.sh

while read pkg; do
  echo "Set version ${pkg}"
  asdf local ${pkg}
done <${this_script_dir}/../.tool-versions

asdf install

mix local.hex --force
mix local.rebar --force
