# corre.sh TAG : tira as fotos do que estiver no clone (roda no Kaggle com GPU)
O=/kaggle/working; tag=$1; NV=$(dirname "$(find /usr/local/nvidia /usr/lib64-nvidia -name libGLX_nvidia.so.0 2>/dev/null | head -1)")
tour() { n=$1; sc=$2; card=$3; shift 3; lf=$O/${tag}_$n.log; mkdir -p /tmp/x_$tag$n /tmp/h_$tag$n; chmod 700 /tmp/x_$tag$n; s=$SECONDS
 ( export XDG_RUNTIME_DIR=/tmp/x_$tag$n HOME=/tmp/h_$tag$n VK_ICD_FILENAMES=/tmp/icd_GLX.json LD_LIBRARY_PATH=$NV
 exec xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --render-thread safe --audio-driver Dummy --rendering-driver vulkan --rendering-method forward_plus --gpu-index $card --disable-vsync --resolution 1920x1080 res://tests/shots/$sc.tscn -- "$@" --tag=$O/${tag} >$lf 2>&1 </dev/null ) & pid=$!
 while kill -0 $pid 2>/dev/null; do sleep 2; if grep -aq TOURFIM $lf || [ $((SECONDS-s)) -ge ${LIM:-1200} ]; then sleep 3; pkill -TERM -P $pid; sleep 2; pkill -KILL -P $pid; kill -KILL $pid 2>/dev/null; break; fi; done
 echo "$tag $n $((SECONDS-s))s $(grep -a -m1 'Using Device' $lf)"; grep -aE "^SHOT|^PLACE|SCRIPT ERROR|SHADER ERROR|Parse Error|TOURFIM" $lf | sort | uniq -c | sort -rn | head -70; }
for j in /tmp/tour_*.json; do tour $(basename $j .json) gfx_tour 0 --tour=$j; done & 
tour cidade hub_tour 1 --cams=${CAMS:-CityOverview@0.18,SpawnEye@0.18,AvenueEye@0.18,CathedralEye@0.18,FountainEye@0.45,CityOverview@0.45,AvenueEye@0.75,NaveEye@0.18} &
wait
