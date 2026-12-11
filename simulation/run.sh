#!/bin/bash
# Run the PWM simulation and report PASS/FAIL automatically

LOG=sim.log

# Run in batch mode (no GUI), save the log
xrun -access +rwc -f filelist.f -l $LOG > /dev/null 2>&1

# Check the result
if grep -q "TEST PASSED" $LOG && ! grep -q "\[FAIL\]" $LOG; then
    echo "RESULT: PASS"
    exit 0
else
    echo "RESULT: FAIL"
    grep "\[FAIL\]" $LOG
    exit 1
fi