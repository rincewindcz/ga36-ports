/*
 * LD_PRELOAD for RVGL: the GA36 display blends the ARGB8888 plane with black,
 * so the alpha RVGL leaves in the frame darkens the picture. Forces alpha to 1
 * in the default framebuffer before every swap.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <GLES2/gl2.h>

typedef struct SDL_Window SDL_Window;

void *SDL_GL_GetProcAddress(const char *proc);

static void (*real_swap)(SDL_Window *);
static void (*gl_get_integerv)(GLenum, GLint *);
static void (*gl_get_booleanv)(GLenum, GLboolean *);
static void (*gl_get_floatv)(GLenum, GLfloat *);
static GLboolean (*gl_is_enabled)(GLenum);
static void (*gl_bind_framebuffer)(GLenum, GLuint);
static void (*gl_disable)(GLenum);
static void (*gl_enable)(GLenum);
static void (*gl_color_mask)(GLboolean, GLboolean, GLboolean, GLboolean);
static void (*gl_clear_color)(GLfloat, GLfloat, GLfloat, GLfloat);
static void (*gl_clear)(GLbitfield);

static int load(void)
{
    gl_get_integerv = SDL_GL_GetProcAddress("glGetIntegerv");
    gl_get_booleanv = SDL_GL_GetProcAddress("glGetBooleanv");
    gl_get_floatv = SDL_GL_GetProcAddress("glGetFloatv");
    gl_is_enabled = SDL_GL_GetProcAddress("glIsEnabled");
    gl_bind_framebuffer = SDL_GL_GetProcAddress("glBindFramebuffer");
    gl_disable = SDL_GL_GetProcAddress("glDisable");
    gl_enable = SDL_GL_GetProcAddress("glEnable");
    gl_color_mask = SDL_GL_GetProcAddress("glColorMask");
    gl_clear_color = SDL_GL_GetProcAddress("glClearColor");
    gl_clear = SDL_GL_GetProcAddress("glClear");
    return gl_get_integerv && gl_get_booleanv && gl_get_floatv && gl_is_enabled && gl_bind_framebuffer &&
           gl_disable && gl_enable && gl_color_mask && gl_clear_color && gl_clear;
}

void SDL_GL_SwapWindow(SDL_Window *window)
{
    static int ready = -1;
    if (!real_swap)
        real_swap = (void (*)(SDL_Window *))dlsym(RTLD_NEXT, "SDL_GL_SwapWindow");
    if (ready < 0)
        ready = load();
    if (ready) {
        GLint fbo;
        GLboolean mask[4], scissor;
        GLfloat color[4];
        gl_get_integerv(GL_FRAMEBUFFER_BINDING, &fbo);
        gl_get_booleanv(GL_COLOR_WRITEMASK, mask);
        gl_get_floatv(GL_COLOR_CLEAR_VALUE, color);
        scissor = gl_is_enabled(GL_SCISSOR_TEST);
        if (fbo)
            gl_bind_framebuffer(GL_FRAMEBUFFER, 0);
        if (scissor)
            gl_disable(GL_SCISSOR_TEST);
        gl_color_mask(GL_FALSE, GL_FALSE, GL_FALSE, GL_TRUE);
        gl_clear_color(0, 0, 0, 1);
        gl_clear(GL_COLOR_BUFFER_BIT);
        gl_color_mask(mask[0], mask[1], mask[2], mask[3]);
        gl_clear_color(color[0], color[1], color[2], color[3]);
        if (scissor)
            gl_enable(GL_SCISSOR_TEST);
        if (fbo)
            gl_bind_framebuffer(GL_FRAMEBUFFER, fbo);
    }
    real_swap(window);
}
