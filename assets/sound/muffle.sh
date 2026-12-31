#!/bin/sh
# Copies of every sound from inside the case as it is heard through the glass, in glass/. A browser plays sounds without filters, so
# they are made here. Run it after changing a sound. Little is left above 500 Hz, so 8000 samples a second hold all of it.
cd "$(dirname "$0")" && mkdir -p glass
for file in bare beat birds boom crickets death dirt dome dry engine far farboom fire glass launch metal rain shatter shot splash stone strike thud thunder whistle wood; do
	for sound in $file.wav $file.ogg $file[0-9].wav; do
		[ -f "$sound" ] && ffmpeg -nostdin -v error -y -i "$sound" -af "lowpass=f=450:p=2,lowpass=f=900:p=2" -ac 1 -ar 8000 "glass/$sound"
	done
done
