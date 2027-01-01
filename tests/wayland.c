// SPDX-License-Identifier: MIT
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES2/gl2.h>
#include <stdbool.h>
#include <stdio.h>
#include <string.h>
#include <wayland-client.h>
#include <wayland-egl.h>

static struct wl_compositor *compositor;

static void add_global(void *data, struct wl_registry *registry,
                       uint32_t name, const char *interface, uint32_t version)
{
    if (!strcmp(interface, "wl_compositor"))
        compositor = wl_registry_bind(registry, name, &wl_compositor_interface, 1);
}

static void remove_global(void *data, struct wl_registry *registry, uint32_t name)
{
}

static const struct wl_registry_listener listener = { add_global, remove_global };

#define CHECK(x) do { if (!(x)) { \
    fprintf(stderr, "%s failed (EGL %#x)\n", #x, eglGetError()); return 1; \
} } while (0)

int main(int argc, char **argv)
{
    bool hardware = argc == 2 && !strcmp(argv[1], "--hardware");
    EGLint cfg[] = { EGL_SURFACE_TYPE, EGL_WINDOW_BIT,
                     EGL_RENDERABLE_TYPE, EGL_OPENGL_ES2_BIT,
                     EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_NONE };
    EGLint ctx[] = { EGL_CONTEXT_CLIENT_VERSION, 2, EGL_NONE };
    EGLConfig config;
    EGLint count;
    unsigned char pixel[4] = {0};
    struct wl_display *display = wl_display_connect(NULL);
    CHECK(display);
    struct wl_registry *registry = wl_display_get_registry(display);
    CHECK(registry);
    wl_registry_add_listener(registry, &listener, NULL);
    CHECK(wl_display_roundtrip(display) >= 0 && compositor);
    struct wl_surface *surface = wl_compositor_create_surface(compositor);
    CHECK(surface);
    struct wl_egl_window *window = wl_egl_window_create(surface, 32, 32);
    CHECK(window);
    EGLDisplay egl = eglGetPlatformDisplay(EGL_PLATFORM_WAYLAND_KHR, display, NULL);
    CHECK(egl != EGL_NO_DISPLAY && eglInitialize(egl, NULL, NULL));
    CHECK(eglBindAPI(EGL_OPENGL_ES_API));
    CHECK(eglChooseConfig(egl, cfg, &config, 1, &count) && count == 1);
    EGLSurface win = eglCreateWindowSurface(egl, config, (EGLNativeWindowType)window, NULL);
    CHECK(win != EGL_NO_SURFACE);
    EGLContext context = eglCreateContext(egl, config, EGL_NO_CONTEXT, ctx);
    CHECK(context != EGL_NO_CONTEXT && eglMakeCurrent(egl, win, win, context));
    const char *renderer = (const char *)glGetString(GL_RENDERER);
    CHECK(renderer);
    printf("Wayland EGL vendor=%s renderer=%s\n", eglQueryString(egl, EGL_VENDOR), renderer);
    CHECK(eglSwapInterval(egl, 0));
    for (int frame = 0; frame < 4; ++frame) {
        int green = frame & 1;
        glClearColor(!green, green, !green, 1);
        glClear(GL_COLOR_BUFFER_BIT);
        glReadPixels(1, 1, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, pixel);
        CHECK(glGetError() == GL_NO_ERROR);
        CHECK(pixel[0] == 255 * !green && pixel[1] == 255 * green &&
              pixel[2] == 255 * !green);
        CHECK(eglSwapBuffers(egl, win) && wl_display_roundtrip(display) >= 0);
    }
    if (hardware)
        CHECK(strstr(renderer, "PowerVR") || strstr(renderer, "Rogue") || strstr(renderer, "BXM"));
    eglMakeCurrent(egl, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    eglDestroyContext(egl, context);
    eglDestroySurface(egl, win);
    eglTerminate(egl);
    wl_egl_window_destroy(window);
    wl_surface_destroy(surface);
    wl_compositor_destroy(compositor);
    wl_registry_destroy(registry);
    wl_display_disconnect(display);
    puts("Wayland GLES readback and swap passed");
    return 0;
}
