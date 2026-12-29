#!/bin/bash
# Films the scenes of tests/shots on the graphics card of a Kaggle notebook, with sound.
#   kaggle_film.sh setup                              virtual screen + the container's own driver
#   kaggle_film.sh film NAME SCENE WxH FPS [args...]  NAME.log and NAME_TAKE.mov in /kaggle/working
#   kaggle_film.sh all FILE                           one film per line, one per card at a time
# The driver must be the one the container already has: a second one from apt has another version
# and Godot dies on it. A film drawn by anything but an NVIDIA card is refused.
# Environment: CARD, the card's index; QUIT, stop after so many frames.
OUT=/kaggle/working
NV=$(dirname "$(find /usr/local/nvidia /usr/lib64-nvidia -name libGLX_nvidia.so.0 2>/dev/null | head -1)")

setup() {
	(apt-get -qq update; apt-get -qq install -y xvfb xauth vulkan-tools libvulkan1 libegl1 \
		libglvnd0 libgl1 libgles2 libxi6 libxkbcommon0 libxkbcommon-x11-0 libsm6 libxrender1 \
		libxcursor1 libxinerama1 libxrandr2 libxxf86vm1 libxfixes3 libx11-xcb1 ffmpeg) \
		>/tmp/apt.log 2>&1
	mkdir -p /usr/share/glvnd/egl_vendor.d /etc/vulkan/icd.d
	echo '{"file_format_version":"1.0.0","ICD":{"library_path":"libEGL_nvidia.so.0"}}' \
		>/usr/share/glvnd/egl_vendor.d/10_nvidia.json
	for kind in GLX EGL; do
		echo '{"file_format_version":"1.0.1","ICD":{"library_path":"'"$NV/lib${kind}_nvidia.so.0"'","api_version":"1.4.312"}}' \
			>"/tmp/icd_$kind.json"
	done
	cp /tmp/icd_GLX.json /etc/vulkan/icd.d/nvidia_icd.json
	echo "$NV" >/etc/ld.so.conf.d/000-nvidia.conf
	ldconfig 2>/dev/null
	nvidia-smi --query-gpu=name,driver_version --format=csv,noheader
	dpkg -l | grep -c libnvidia-gl
	VK_ICD_FILENAMES=/tmp/icd_GLX.json vulkaninfo --summary 2>/dev/null | grep deviceName
}

film() {
	local name=$1 scene=$2 size=$3 rate=$4 card=${CARD:-0}
	shift 4
	export XDG_RUNTIME_DIR=/tmp/xdg_$name HOME=/tmp/home_$name
	export VK_ICD_FILENAMES=${ICD:-/tmp/icd_GLX.json} LD_LIBRARY_PATH=$NV
	mkdir -p "$XDG_RUNTIME_DIR" "$HOME"
	chmod 700 "$XDG_RUNTIME_DIR"
	local start=$SECONDS
	timeout "${LIMIT:-7000}" xvfb-run -a -s "-screen 0 ${size}x24" godot --path . \
		--render-thread safe --audio-driver Dummy --rendering-driver vulkan \
		--rendering-method forward_plus --gpu-index "$card" --resolution "$size" \
		--fixed-fps "$rate" --disable-vsync ${QUIT:+--quit-after $QUIT} \
		--write-movie "/tmp/$name.avi" "res://tests/shots/$scene.tscn" -- "$@" \
		>"$OUT/$name.log" 2>&1 </dev/null
	echo "$name rc=$? $((SECONDS - start)) s; $(grep -a -m1 'Using Device' "$OUT/$name.log")"
	unset LD_LIBRARY_PATH
	grep -a 'frames at' "$OUT/$name.log"
	if ! grep -aq 'Using Device.*NVIDIA' "$OUT/$name.log"; then
		echo "$name REFUSED: not drawn by the card"
		return 1
	fi
	if [ -n "$QUIT" ]; then
		ffmpeg -nostdin -loglevel error -y -i "/tmp/$name.avi" -c:v libx264 -crf 16 \
			-pix_fmt yuv420p -c:a pcm_s16le "$OUT/${name}_test.mov"
	fi
	grep -a CUES "$OUT/$name.log" | while read -r _ take from to; do
		ffmpeg -nostdin -loglevel error -y -i "/tmp/$name.avi" \
			-vf "trim=start_frame=$from:end_frame=$to,setpts=PTS-STARTPTS" \
			-af "atrim=start=$(python3 -c "print($from/$rate)"):end=$(python3 -c "print($to/$rate)"),asetpts=PTS-STARTPTS" \
			-c:v libx264 -pix_fmt yuv420p -crf 14 -preset veryfast -c:a pcm_s16le \
			"$OUT/${name}_$take.mov"
	done
	rm -f "/tmp/$name.avi"
}

all() {
	local cards index=0
	cards=$(nvidia-smi -L | wc -l)
	for ((card = 0; card < cards; card++)); do
		(
			index=0
			while read -r line; do
				((index++ % cards == card)) && CARD=$card film $line
			done <"$1"
		) &
	done
	wait
}

"$@"
