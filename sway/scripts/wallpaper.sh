#!/usr/bin/bash

pkill awww
# Clear cache
awww clear-cache
# Start daemon
awww-daemon & sleep 0.5
# Set wallpaper
awww img "/run/media/trang/C062DD9562DD9090/.donttouch/76B6FCE8-6DCB-47F2-8B33-73C95216366A.jpg" \
    --transition-step 4 \
    --transition-fps 60 \
    --transition-type grow \
    --transition-angle 30 \
    --transition-duration 1 \
