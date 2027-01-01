// SPDX-License-Identifier: MIT
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES2/gl2.h>
#include <gbm.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

int main(void)
{
    int fd = open("/dev/dri/renderD128", O_RDWR | O_CLOEXEC);
    if (fd < 0) { perror("open render node"); return 1; }
    struct gbm_device *gbm = gbm_create_device(fd);
    if (!gbm) { perror("gbm_create_device"); return 1; }
    PFNEGLGETPLATFORMDISPLAYPROC get_platform_display =
        (PFNEGLGETPLATFORMDISPLAYPROC)eglGetProcAddress("eglGetPlatformDisplay");
    if (!get_platform_display) {
        fputs("eglGetPlatformDisplay unavailable\n", stderr);
        return 1;
    }
    EGLDisplay display = get_platform_display(EGL_PLATFORM_GBM_KHR, gbm, NULL);
    if (display == EGL_NO_DISPLAY) {
        fprintf(stderr, "eglGetPlatformDisplay failed (%#x)\n", eglGetError());
        return 1;
    }
    EGLint major, minor;
    if (!eglInitialize(display, &major, &minor)) {
        fprintf(stderr, "eglInitialize failed (%#x)\n", eglGetError());
        return 1;
    }
    EGLint config_attrs[] = {
        EGL_SURFACE_TYPE, EGL_PBUFFER_BIT,
        EGL_RENDERABLE_TYPE, EGL_OPENGL_ES2_BIT,
        EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_NONE
    };
    EGLConfig config;
    EGLint count;
    if (!eglChooseConfig(display, config_attrs, &config, 1, &count) || count != 1)
        return 1;
    if (!eglBindAPI(EGL_OPENGL_ES_API))
        return 1;
    EGLint context_attrs[] = { EGL_CONTEXT_CLIENT_VERSION, 2, EGL_NONE };
    EGLContext context = eglCreateContext(display, config, EGL_NO_CONTEXT,
                                          context_attrs);
    EGLint surface_attrs[] = { EGL_WIDTH, 32, EGL_HEIGHT, 32, EGL_NONE };
    EGLSurface surface = eglCreatePbufferSurface(display, config, surface_attrs);
    if (context == EGL_NO_CONTEXT || surface == EGL_NO_SURFACE ||
        !eglMakeCurrent(display, surface, surface, context))
        return 1;
    const char *renderer = (const char *)glGetString(GL_RENDERER);
    const char *vendor = (const char *)glGetString(GL_VENDOR);
    if (!renderer || !vendor)
        return 1;
    printf("GBM EGL vendor=%s renderer=%s\n", vendor, renderer);
    if (!strstr(renderer, "PowerVR") && !strstr(renderer, "Rogue") &&
        !strstr(renderer, "BXM")) {
        fputs("Expected a PowerVR renderer\n", stderr);
        return 1;
    }
    unsigned char pixel[4] = {0};
    glClearColor(1, 0, 1, 1);
    glClear(GL_COLOR_BUFFER_BIT);
    glReadPixels(1, 1, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, pixel);
    if (glGetError() != GL_NO_ERROR || pixel[0] != 255 || pixel[1] || pixel[2] != 255)
        return 1;
    puts("GBM GLES readback passed");
    eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    eglDestroyContext(display, context);
    eglDestroySurface(display, surface);
    eglTerminate(display);
    gbm_device_destroy(gbm);
    close(fd);
    return 0;
}
