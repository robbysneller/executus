#!/bin/bash

while read line
do
  echo "YOU HAVE AWAKENED ME TOO SOON"
done < "${1:-/dev/stdin}"
