cd ~/nebulahub
cp ~/storage/downloads/nebulahub.zip .
unzip -o nebulahub.zip
cp -r nebulahub/. .
rm -rf nebulahub nebulahub.zip
git add -A
git commit -m "fix: drop audio/networking libs, confirmed cause of create-eboot failure"
git push origin main
cd ~/nebulahub
mkdir -p src/stubs
cat > src/stubs/audio_stub.cpp << 'EOF'
// NEBULA HUB — audio stub
//
// SDL2's internal PS4 audio backend (SDL_ps4audio.c, compiled into
// libSDL2.a) references these 4 functions unconditionally — pulling
// in that object file from the archive has nothing to do with
// whether our own code passes SDL_INIT_AUDIO to SDL_Init(). Our app
// never actually opens an audio device, so these are never called at
// runtime; they only need to exist so the linker is satisfied without
// us having to link the real SceAudioOut system library.
//
// If real audio is ever added later, replace these with the real
// calls and re-add -lSceAudioOut to the Makefile's LIBS.

#include <cstdint>

extern "C" {

int32_t sceAudioOutInit(void) {
    return -1;
}

int32_t sceAudioOutOpen(int32_t userId, int32_t type, int32_t index,
                        uint32_t len, uint32_t freq, uint32_t param) {
    (void)userId; (void)type; (void)index; (void)len; (void)freq; (void)param;
    return -1;
}

int32_t sceAudioOutOutput(int32_t handle, const void* ptr) {
    (void)handle; (void)ptr;
    return -1;
}

int32_t sceAudioOutClose(int32_t handle) {
    (void)handle;
    return -1;
}

}
EOF

sed -i '/src\/ui\/screens.cpp/a\    src/stubs/audio_stub.cpp' Makefile
grep -A 8 "^SRCS" Makefile
git add -A
git commit -m "fix: stub the 4 SceAudioOut symbols SDL2 pulls in unconditionally"
git push origin main
cd ~/nebulahub
nano Makefile
cd ~/nebulahub
