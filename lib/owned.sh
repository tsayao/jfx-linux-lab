#
# Copyright (c) 2026, Thiago Sayão. All rights reserved.
# DO NOT ALTER OR REMOVE COPYRIGHT NOTICES OR THIS FILE HEADER.
#
# This code is free software; you can redistribute it and/or modify it
# under the terms of the GNU General Public License version 2 only, as
# published by the Free Software Foundation.  The copyright holder designates
# this particular file as subject to the "Classpath" exception as provided
# in the LICENSE file that accompanied this code.
#
# This code is distributed in the hope that it will be useful, but WITHOUT
# ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or
# FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License
# version 2 for more details (a copy is included in the LICENSE file that
# accompanied this code).
#
# You should have received a copy of the GNU General Public License version
# 2 along with this work; if not, write to the Free Software Foundation,
# Inc., 51 Franklin St, Fifth Floor, Boston, MA 02110-1301 USA.
#

# Runs a command in its own process group, which ends when the process given
# ends: jfx-linux-lab runs the build in the container with it, as a signal to
# jfx-linux-lab does not reach the container. The processes below the command
# that leave its group end with it too, such as the daemon of Gradle, which
# has a session of its own and would otherwise go on building WebKit: they are
# taken each second, as they may be left without their parent at the end.
#
# Usage: sh owned.sh OWNER COMMAND [ARGUMENTS...]

# The processes below the one given, from /proc
descendants() {
    cat /proc/[0-9]*/stat 2>/dev/null | awk -v root="$1" '{
        rest = $0
        sub(/^.*\) /, "", rest)
        split(rest, field, " ")
        parent[$1] = field[2]
    }
    END {
        found[root] = 1
        do {
            more = 0
            for (pid in parent) {
                if (!(pid in found) && (parent[pid] in found)) { found[pid] = 1; more = 1 }
            }
        } while (more)
        for (pid in found) if (pid != root) print pid
    }'
}

owner=$1
shift
setsid "$@" &
child=$!
(below=
 while kill -0 "$owner" 2>/dev/null && kill -0 "$child" 2>/dev/null; do
     below=$(descendants "$child")
     sleep 1
 done
 kill -TERM -- "-$child"
 kill -TERM $below $(descendants "$child")) > /dev/null 2>&1 &
wait "$child"
