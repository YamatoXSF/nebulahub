// NEBULA HUB — Main Entry Point
// PS4 Homebrew | OpenOrbis Toolchain | SDL2

#include "nebula.h"
#include "ui/renderer.h"
#include "ui/screens.h"
#include "net/fetcher.h"
#include "db/database.h"
#include "input/controller.h"
#include "install/installer.h"

#include <sys/types.h>   // defines u_short/u_int needed by orbis/_types/kernel.h

#include <orbis/libkernel.h>
#include <orbis/UserService.h>
#include <orbis/SystemService.h>
#include <orbis/Pad.h>

#include <SDL2/SDL.h>
#include <SDL2/SDL_image.h>

#include <cstdio>
#include <cstring>

// ─────────────────────────────────────────────
//  Boot
// ─────────────────────────────────────────────

int main() {

    // PS4 service init
    sceUserServiceInitialize(nullptr);
    scePadInit();

    OrbisUserServiceUserId userId = 0;   // real signature: int sceUserServiceGetInitialUser(int*)
    sceUserServiceGetInitialUser(&userId);

    // SDL init
    SDL_Init(SDL_INIT_VIDEO);  // audio never used — dropping it avoids pulling in SceAudioOut
    IMG_Init(IMG_INIT_PNG | IMG_INIT_JPG);
    // TTF_Init() removed — SDL2_ttf isn't bundled in this toolchain image.
    // Text rendering is temporarily disabled; see Renderer::text().

    SDL_Window* window = SDL_CreateWindow(
        "NEBULA HUB",
        SDL_WINDOWPOS_CENTERED,
        SDL_WINDOWPOS_CENTERED,
        SCREEN_W, SCREEN_H,
        SDL_WINDOW_FULLSCREEN
    );

    SDL_Renderer* renderer = SDL_CreateRenderer(
        window, -1,
        SDL_RENDERER_ACCELERATED | SDL_RENDERER_PRESENTVSYNC
    );

    SDL_RenderSetLogicalSize(renderer, SCREEN_W, SCREEN_H);

    // Core systems
    Renderer  gfx(renderer);
    Database  db;
    Fetcher   net;
    Controller ctrl(userId);
    Installer installer(userId);

    db.load("/data/NEBULAHUB/db.json");
    net.setManifestUrl(MANIFEST_URL);

    // Fetch manifest in background if stale
    if (db.isStale()) {
        net.fetchManifestAsync([&](bool ok) {
            if (ok) db.importManifest(net.getManifest());
        });
    }

    // UI state machine
    ScreenManager screens(gfx, db, net, ctrl, installer);
    screens.push(ScreenID::Home);

    // Main loop
    bool running = true;
    while (running) {

        SDL_Event ev;
        while (SDL_PollEvent(&ev)) {
            if (ev.type == SDL_QUIT) running = false;
        }

        ctrl.poll();

        if (ctrl.pressed(PAD_BUTTON_OPTIONS)) {
            if (screens.depth() == 1) running = false;
            else screens.pop();
        }

        screens.update();
        gfx.clear();
        screens.render();
        gfx.present();
    }

    // Cleanup
    db.save("/data/NEBULAHUB/db.json");
    // TTF_Quit() removed to match — see note above.
    IMG_Quit();
    SDL_DestroyRenderer(renderer);
    SDL_DestroyWindow(window);
    SDL_Quit();
    return 0;
}
