#!/bin/sh
# 7 Nov 2026: aaj ke liye saare order sirf Ritik ko — sirf deliveryDispatch live par
cd "$(dirname "$0")" || exit 1
firebase deploy --only functions:deliveryDispatch --project pawanveg-official
