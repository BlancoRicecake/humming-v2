#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "app_links/app_links_plugin_c_api.h"

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // app_links 6.x delivers cold-start links from argv, but an OAuth callback
  // must reach the existing process which owns the PKCE verifier/session.
  // Forward callbacks only; normal launches retain their existing behavior.
  const auto arguments = GetCommandLineArguments();
  bool link = false;
  bool is_callback = false;
  for (const auto& argument : arguments) {
    constexpr char scheme[] = "humtrack:";
    if (::_strnicmp(argument.c_str(), scheme, sizeof(scheme) - 1) == 0) {
      link = true;
    }
    constexpr char callback[] = "humtrack://auth/callback";
    const size_t length = sizeof(callback) - 1;
    if (argument.compare(0, length, callback) == 0 &&
        (argument.size() == length || argument[length] == '?' ||
         argument[length] == '#')) {
      is_callback = true;
      HWND existing = ::FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", L"HumTrack");
      if (existing != nullptr) {
        SendAppLink(existing);
        if (::IsIconic(existing)) ::ShowWindow(existing, SW_RESTORE);
        ::SetForegroundWindow(existing);
        return EXIT_SUCCESS;
      }
    }
  }
  // The sign-in return is the only humtrack: link there is. Any other one
  // (any web page can ask the browser to open one) starts nothing: a second
  // copy of the program would share the song library with the first.
  if (link && !is_callback) {
    return EXIT_SUCCESS;
  }
  // One program at a time: two would share one song library, and whichever
  // saved last would win. Started again, the program brings its window to
  // the front instead. Not for the separate tool windows (--vocal-compare,
  // --grid-edit, the smoke run), and not for a copy started for checking by
  // hand beside the real one (HUMTRACK_QA_SECOND_INSTANCE=1; it has its own
  // folders and must not stand in the real program's way either).
  const wchar_t* command = ::GetCommandLineW();
  const bool tool_window =
      command != nullptr && (wcsstr(command, L"--vocal-compare") != nullptr ||
                             wcsstr(command, L"--grid-edit") != nullptr ||
                             wcsstr(command, L"--humtrack-smoke") != nullptr);
  wchar_t qa[4] = {};
  const bool qa_copy =
      ::GetEnvironmentVariableW(L"HUMTRACK_QA_SECOND_INSTANCE", qa, 4) == 1 &&
      qa[0] == L'1';
  if (!qa_copy) {
    // The same name says "the program is running" to the installer
    // (infra/windows/humtrack.iss waits for it to go, not for a window title
    // that a folder window may also carry). Held until the process ends.
    ::CreateMutexW(nullptr, FALSE, L"HumTrackProgramRunning");
    if (::GetLastError() == ERROR_ALREADY_EXISTS && !tool_window) {
      // The other one may still be opening its window: give it two seconds.
      // If there is no window even then, it is not a program anyone can use
      // (it hangs, or is closing), and this one starts.
      for (int tries = 0; tries < 10; ++tries) {
        HWND existing =
            ::FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", L"HumTrack");
        if (existing != nullptr) {
          if (::IsIconic(existing)) ::ShowWindow(existing, SW_RESTORE);
          ::SetForegroundWindow(existing);
          return EXIT_SUCCESS;
        }
        ::Sleep(200);
      }
    }
  }
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  const wchar_t* title = wcsstr(GetCommandLineW(), L"--vocal-compare")
                            ? L"HumTrack - Vocal A/B"
                             : wcsstr(GetCommandLineW(), L"--grid-edit")
                                 ? L"HumTrack - Grid Edit"
                                 : L"HumTrack";
  if (!window.Create(title, origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
