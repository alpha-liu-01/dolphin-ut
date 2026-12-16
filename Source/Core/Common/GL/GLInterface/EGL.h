// Copyright 2008 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <string>
#include <vector>

#include "Common/GL/GLContext.h"

class GLContextEGL : public GLContext
{
public:
  virtual ~GLContextEGL() override;

  bool IsHeadless() const override;

  std::unique_ptr<GLContext> CreateSharedContext() override;

  bool MakeCurrent() override;
  bool ClearCurrent() override;

  void UpdateSurface(void* window_handle) override;

  void Swap() override;
  void SwapInterval(int interval) override;

  void* GetFuncAddress(const std::string& name) override;

protected:
  virtual EGLDisplay OpenEGLDisplay();
  virtual EGLNativeWindowType GetEGLNativeWindow(EGLConfig config);

  bool Initialize(const WindowSystemInfo& wsi, bool stereo, bool core) override;

  bool CreateWindowSurface();
  void DestroyWindowSurface();
  void DetectMode();
  void DestroyContext();

  WindowSystemInfo m_wsi = {};

  EGLConfig m_config;
  bool m_supports_surfaceless = false;
  // Whether this context may eglTerminate its display when it goes. Not when the display belongs to
  // the window system's other users in the process: on Wayland, eglGetDisplay(wl_display) gives the
  // toolkit's own EGLDisplay (Qt's), and terminating it broke the toolkit's next window surface. A
  // member, not a virtual function: DestroyContext runs from the base class's destructor.
  bool m_owns_display = true;
  std::vector<int> m_attribs;

  EGLSurface m_egl_surface = EGL_NO_SURFACE;
  EGLContext m_egl_context = EGL_NO_CONTEXT;
  EGLDisplay m_egl_display = EGL_NO_DISPLAY;
};
