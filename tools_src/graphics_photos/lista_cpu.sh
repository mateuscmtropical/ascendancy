# lista_cpu.sh TAG LISTA : uma linha por foto "NOME CENA args..." (@O = saida); 4 por vez, por CPU
O=/kaggle/working; tag=$1; S=${SIZE:-1280x720}
{ command -v xvfb-run && ls /usr/share/vulkan/icd.d/lvp*.json; } >/dev/null 2>&1 || (apt-get -qq update; apt-get -qq install -y xvfb xauth mesa-vulkan-drivers vulkan-tools libvulkan1 libegl1 libgl1 libxi6 libxkbcommon0 libxkbcommon-x11-0 libsm6 libxrender1 libxcursor1 libxinerama1 libxrandr2 libxfixes3 libx11-xcb1) >/tmp/apt.log 2>&1
export VK_ICD_FILENAMES=$(ls /usr/share/vulkan/icd.d/lvp*.json | head -1)
grep -rl filter_linear_mipmap_anisotropic --include=*.gdshader* . | xargs -r sed -i 's/filter_linear_mipmap_anisotropic/filter_linear_mipmap/'
cp /tmp/sem_nan.gd _sem_nan.gd; grep -q SemNan project.godot || sed -i 's#^\[autoload\]#[autoload]\n\nSemNan="*res://_sem_nan.gd"#' project.godot
printf "[display]\nwindow/size/viewport_width=${S%x*}\nwindow/size/viewport_height=${S#*x}\n[application]\nrun/flush_stdout_on_print=true\n" > override.cfg
um() { n=$1; sc=$2; shift 2; lf=$O/${tag}_$n.log; export XDG_RUNTIME_DIR=/tmp/x_$tag$n HOME=/tmp/h_$tag$n; mkdir -p $XDG_RUNTIME_DIR $HOME; chmod 700 $XDG_RUNTIME_DIR; s=$SECONDS
 timeout -k 10 ${LIM:-1500} xvfb-run -a -s "-screen 0 ${S}x24" godot --path . --render-thread safe --audio-driver Dummy --rendering-driver vulkan --rendering-method forward_plus --disable-vsync --resolution $S res://tests/shots/$sc.tscn -- "$@" --shot-out=$O/${tag}_$n.png >$lf 2>&1 </dev/null
 echo "FOTO $tag $n rc=$? $((SECONDS-s))s"; grep -aE "SCRIPT ERROR|SHADER ERROR|Parse Error|^ *[0-9]+ *\||error" $lf | sort | uniq -c | head -12; }
while read -r l; do [ -z "$l" ] && continue; while [ $(jobs -r | wc -l) -ge ${N:-4} ]; do sleep 1; done; eval "um $l" & done < $2; wait
