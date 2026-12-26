#!/bin/sh
# 26 Oct 2026: nearest driver + "sab ne mana" dobara bhejna — sirf ye do function live par
cd "$(dirname "$0")" || exit 1
firebase deploy --only functions:deliveryDispatch,functions:driverRequestSweeper --project pawanveg-official
