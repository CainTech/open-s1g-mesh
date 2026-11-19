#!/usr/bin/env bash
# open-s1g-mesh - check /etc/s1g-mesh/mesh.conf without touching the radio.
#   sudo /opt/s1g-mesh/scripts/check-config.sh
# SPDX-License-Identifier: GPL-2.0-or-later
HM_ROOT="${HM_ROOT:-/opt/s1g-mesh}"
# shellcheck source=../lib/common.sh
. "$HM_ROOT/lib/common.sh"
hm_load_config
hm_validate
ok "config OK: country $COUNTRY (driver $MORSE_COUNTRY), channel $CHANNEL, ${CHWIDTH_MHZ} MHz, op_class $OP_CLASS, ${BATMAN_ALGO:-BATMAN_IV}"
echo "         Reminder: you, the operator, are responsible for the radio being legal where you use it."
