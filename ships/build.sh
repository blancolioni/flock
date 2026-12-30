#!/bin/sh
#  Compile a program in Ada for the computer of a ship:
#
#     ships/build.sh ships/closest_ada.adb
#
#  This writes ships/closest_ada.bin. The file has one procedure, with the
#  name of the file, that is called in each step.
#
#  MINERVA and MACRO11 say where the compiler and the assembler are. Without
#  them, we look in the folders minerva and macro-11 next to this repository.

set -e

if [ $# -ne 1 ] || [ ! -f "$1" ]; then
   echo "usage: $0 program.adb" >&2
   exit 2
fi

ships=$(cd "$(dirname "$0")" && pwd)
source=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
name=$(basename "$1" .adb | tr '[:upper:]' '[:lower:]')
minerva=${MINERVA:-$ships/../../minerva/bin/minerva-driver}
macro11=${MACRO11:-$ships/../../macro-11/bin/macro11-driver}

#  On Windows, there may also be one for Linux
if [ -f "$minerva.exe" ]; then minerva=$minerva.exe; fi
if [ -f "$macro11.exe" ]; then macro11=$macro11.exe; fi

for tool in "$minerva" "$macro11"; do
   if ! command -v "$tool" > /dev/null; then
      echo "$0: cannot find $tool" >&2
      exit 1
   fi
done

#  Both write other files too, in the current directory
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"

"$minerva" -a pdp11 "$source"

if ! grep -q "^$name:" "$name.s" 2> /dev/null; then
   echo "$0: there is no procedure $name in $1" >&2
   exit 1
fi

{
   cat "$ships/start.s"
   echo "main:   jmp @#$name"
   cat "$name.s"
} > program.s

"$macro11" program.s --output=program.bin
cp program.bin "${source%.adb}.bin"
