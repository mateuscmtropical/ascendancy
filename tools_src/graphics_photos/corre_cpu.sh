# corre_cpu.sh TAG : fotos por CPU (lavapipe) do que estiver no clone
O=/kaggle/working; tag=$1; S=${SIZE:-1280x720}
{ command -v xvfb-run && ls /usr/share/vulkan/icd.d/lvp*.json; } >/dev/null 2>&1 || (apt-get -qq update; apt-get -qq install -y xvfb xauth mesa-vulkan-drivers vulkan-tools libvulkan1 libegl1 libgl1 libxi6 libxkbcommon0 libxkbcommon-x11-0 libsm6 libxrender1 libxcursor1 libxinerama1 libxrandr2 libxfixes3 libx11-xcb1) >/tmp/apt.log 2>&1
LVP=$(ls /usr/share/vulkan/icd.d/lvp*.json | head -1); echo "LVP $LVP"; [ -n "$LVP" ] || { echo "ERROR sem lavapipe"; tail -5 /tmp/apt.log; exit 1; }
grep -rl filter_linear_mipmap_anisotropic --include=*.gdshader* . | xargs sed -i 's/filter_linear_mipmap_anisotropic/filter_linear_mipmap/'
cp /tmp/sem_nan.gd _sem_nan.gd; grep -q SemNan project.godot || sed -i 's#^\[autoload\]#[autoload]\n\nSemNan="*res://_sem_nan.gd"#' project.godot
printf "[display]\nwindow/size/viewport_width=${S%x*}\nwindow/size/viewport_height=${S#*x}\n[application]\nrun/flush_stdout_on_print=true\n" > override.cfg
tour() { n=$1; sc=$2; shift 2; lf=$O/${tag}_$n.log; mkdir -p /tmp/x_$tag$n /tmp/h_$tag$n; chmod 700 /tmp/x_$tag$n; s=$SECONDS
 ( export XDG_RUNTIME_DIR=/tmp/x_$tag$n HOME=/tmp/h_$tag$n VK_ICD_FILENAMES=$LVP
 exec xvfb-run -a -s "-screen 0 ${S}x24" godot --path . --render-thread safe --audio-driver Dummy --rendering-driver vulkan --rendering-method forward_plus --disable-vsync --resolution $S res://tests/shots/$sc.tscn -- "$@" --samples=3 --tag=$O/${tag} >$lf 2>&1 </dev/null ) & pid=$!
 while kill -0 $pid 2>/dev/null; do sleep 2; m=$(free -m | awk "NR==2{print \$3}"); [ $m -gt ${pico:-0} ] && pico=$m; if grep -aq TOURFIM $lf || [ $((SECONDS-s)) -ge ${LIM:-5400} ]; then sleep 3; pkill -TERM -P $pid; sleep 2; pkill -KILL -P $pid; kill -KILL $pid 2>/dev/null; break; fi; done
 echo "$tag $n pico_mb=$pico de $(free -m | awk "NR==2{print \$2}") $((SECONDS-s))s $(grep -a -m1 'Using Device' $lf)"; grep -aE "^SHOT|^PLACE|SCRIPT ERROR|SHADER ERROR|Parse Error|TOURFIM" $lf | sort | uniq -c | sort -rn | head -70; }
# a cidade antes: cada mundo gasta muita memoria, nunca dois juntos
[ -z "$CAMS" ] || tour cidade hub_tour --cams=$CAMS
for j in /tmp/tour_*.json; do [ -f $j ] && { n=$(basename $j .json); tour $n gfx_tour --tour=$j; }; done
