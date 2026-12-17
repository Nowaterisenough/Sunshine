// Native first run. Only the embedded service/driver installer needs elevation.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#define _WIN32_WINNT 0x0a00
#include <windows.h>
#include <bcrypt.h>
#include <commctrl.h>
#include <shellapi.h>
#include <shlobj.h>
#include <shlwapi.h>
#include <wrl/client.h>
#include <array>
#include <filesystem>
#include <string>
#include <system_error>

namespace {
  namespace fs = std::filesystem;
  using Microsoft::WRL::ComPtr;
  const bool chinese = PRIMARYLANGID(GetUserDefaultUILanguage()) == LANG_CHINESE;
  const wchar_t *text(const wchar_t *zh, const wchar_t *en) { return chinese ? zh : en; }
  constexpr auto appKey = LR"(SOFTWARE\AlkaidLab\Sunshine)";
  constexpr auto installKey = LR"(SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{B16E5C0D-7B8A-4E3B-9F1A-2D4C6E8F0A1B}_is1)";

  void require(bool success, DWORD error = ERROR_INVALID_DATA) {
    if (!success) throw std::system_error(error, std::system_category());
  }

  std::wstring setting(const wchar_t *key, const wchar_t *name, DWORD view = RRF_SUBKEY_WOW6464KEY) {
    wchar_t value[2048]{};
    DWORD size = sizeof(value);
    return RegGetValueW(HKEY_LOCAL_MACHINE, key, name, RRF_RT_REG_SZ | view, nullptr, value, &size) == ERROR_SUCCESS ? value : L"";
  }

  std::wstring resourceString(int id) {
    const wchar_t *value = nullptr;
    int length = LoadStringW(nullptr, id, reinterpret_cast<LPWSTR>(&value), 0);
    require(length > 0);
    return {value, static_cast<size_t>(length)};
  }

  struct Choice {
    const wchar_t *key;
    const wchar_t *caption;
    bool selected;
    const wchar_t *detail = nullptr;
  };

  Choice choices[] = {
    {L"vdd", text(L"Zako 虚拟显示器", L"Zako virtual display"), true,
     text(L"支持无显示器串流和 HDR", L"Headless streaming and HDR")},
    {L"gamepad", text(L"ViGEmBus 虚拟手柄", L"ViGEmBus gamepad"), true,
     text(L"模拟 Xbox 360 和 DualShock 4", L"Emulates Xbox 360 and DualShock 4")},
    {L"vmouse", text(L"Zako 虚拟鼠标", L"Zako virtual mouse"), false,
     text(L"需要 Windows 11 或更高版本", L"Requires Windows 11 or later")},
    {L"cable", text(L"VB-CABLE 虚拟音频", L"VB-CABLE audio"), false,
     text(L"在线安装", L"Online installation")},
    {L"ds5", text(L"DualSense 扩展", L"DualSense extension"), false,
     text(L"在线安装，需单独配置 USB/IP", L"Download and set up USB/IP separately")},
    {L"autostart", text(L"开机启动", L"Start at boot"), true},
    {L"firewall", text(L"配置防火墙", L"Configure firewall"), true},
    {L"desktopicon", text(L"创建桌面快捷方式", L"Create desktop shortcuts"), true},
  };

  bool mouseSupported() {
    return _wtoi(setting(LR"(SOFTWARE\Microsoft\Windows NT\CurrentVersion)", L"CurrentBuildNumber").c_str()) >= 22000;
  }

  void restoreChoices() {
    const auto selected = setting(installKey, L"Inno Setup: Selected Components");
    const auto tasks = setting(installKey, L"Inno Setup: Selected Tasks");
    for (auto &choice : choices) {
      const std::wstring key(choice.key);
      if (!selected.empty()) {
        const auto &list = key == L"desktopicon" ? tasks : selected;
        choice.selected = (L"," + list + L",").find(L"," + key + L",") != std::wstring::npos;
      }
      DWORD value, size = sizeof(value);
      if (RegGetValueW(HKEY_LOCAL_MACHINE, LR"(SOFTWARE\AlkaidLab\Sunshine\Components)", choice.key,
                       RRF_RT_REG_DWORD | RRF_SUBKEY_WOW6464KEY, nullptr, &value, &size) == ERROR_SUCCESS)
        choice.selected = value != 0;
    }
    if (!mouseSupported()) choices[2].selected = false;
  }

  INT_PTR CALLBACK options(HWND window, UINT message, WPARAM wParam, LPARAM lParam) {
    if (message == WM_INITDIALOG) {
      SetWindowTextW(window, text(L"选择组件", L"Choose components"));
      SetDlgItemTextW(window, 220, text(L"驱动与扩展", L"Drivers and extensions"));
      SetDlgItemTextW(window, 221, text(L"安装选项", L"Installation options"));
      for (size_t i = 0; i < std::size(choices); ++i) {
        SetDlgItemTextW(window, 200 + i, choices[i].caption);
        if (choices[i].detail) SetDlgItemTextW(window, 210 + i, choices[i].detail);
        CheckDlgButton(window, 200 + i, choices[i].selected ? BST_CHECKED : BST_UNCHECKED);
      }
      EnableWindow(GetDlgItem(window, 202), mouseSupported());
      SetDlgItemTextW(window, IDOK, text(L"确定", L"OK"));
      SetDlgItemTextW(window, IDCANCEL, text(L"取消", L"Cancel"));
      SetFocus(GetDlgItem(window, IDOK));
      return FALSE;
    }
    if (message == WM_CTLCOLORDLG || message == WM_CTLCOLORSTATIC) {
      auto dc = reinterpret_cast<HDC>(wParam);
      SetBkColor(dc, GetSysColor(COLOR_WINDOW));
      if (message == WM_CTLCOLORSTATIC) {
        const int id = GetDlgCtrlID(reinterpret_cast<HWND>(lParam));
        if (id == 220 || id == 221) SetTextColor(dc, GetSysColor(COLOR_HOTLIGHT));
        if (id >= 210 && id <= 214) SetTextColor(dc, GetSysColor(COLOR_GRAYTEXT));
      }
      return reinterpret_cast<INT_PTR>(GetSysColorBrush(COLOR_WINDOW));
    }
    if (message != WM_COMMAND) return FALSE;
    const auto id = LOWORD(wParam);
    if (id >= 210 && id <= 214 && HIWORD(wParam) == STN_CLICKED) {
      const auto checkbox = GetDlgItem(window, id - 10);
      if (IsWindowEnabled(checkbox)) SendMessageW(checkbox, BM_CLICK, 0, 0);
      return TRUE;
    }
    if (id != IDOK && id != IDCANCEL) return FALSE;
    if (id == IDOK) {
      for (size_t i = 0; i < std::size(choices); ++i)
        choices[i].selected = IsDlgButtonChecked(window, 200 + i) == BST_CHECKED;
    }
    EndDialog(window, id);
    return TRUE;
  }

  void extract(int id, const fs::path &path) {
    auto info = FindResourceW(nullptr, MAKEINTRESOURCEW(id), RT_RCDATA);
    require(info != nullptr);
    const auto size = SizeofResource(nullptr, info);
    auto data = static_cast<PUCHAR>(LockResource(LoadResource(nullptr, info)));
    require(size && data);
    if (id == 101) {
      std::array<unsigned char, 32> digest{};
      require(BCryptHash(BCRYPT_SHA256_ALG_HANDLE, nullptr, 0, data, size, digest.data(), digest.size()) == 0);
      std::wstring actual;
      constexpr auto hex = L"0123456789abcdef";
      for (auto byte : digest) {
        actual += hex[byte >> 4];
        actual += hex[byte & 15];
      }
      require(actual == resourceString(2), ERROR_CRC);
    }
    HANDLE output = CreateFileW(path.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (output == INVALID_HANDLE_VALUE) throw std::system_error(GetLastError(), std::system_category());
    DWORD written = 0;
    bool ok = WriteFile(output, data, size, &written, nullptr) && written == size;
    CloseHandle(output);
    require(ok, ERROR_WRITE_FAULT);
  }

  struct TempFiles {
    fs::path dir;
    TempFiles() {
      GUID guid{};
      wchar_t name[40];
      require(SUCCEEDED(CoCreateGuid(&guid)) && StringFromGUID2(guid, name, 40));
      dir = fs::temp_directory_path() / name;
      require(fs::create_directory(dir));
    }
    ~TempFiles() {
      std::error_code ignored;
      fs::remove(dir / L"Sunshine.Engine.exe", ignored);
      fs::remove(dir / L"LICENSE.txt", ignored);
      fs::remove(dir, ignored);
    }
  };

  HRESULT CALLBACK onDialog(HWND window, UINT event, WPARAM, LPARAM link, LONG_PTR context) {
    if (event == TDN_CREATED) {
      auto icon = LoadIconW(GetModuleHandleW(nullptr), MAKEINTRESOURCEW(1));
      SendMessageW(window, WM_SETICON, ICON_SMALL, reinterpret_cast<LPARAM>(icon));
      SendMessageW(window, TDM_SET_BUTTON_ELEVATION_REQUIRED_STATE, IDOK, TRUE);
    } else if (event == TDN_HYPERLINK_CLICKED) {
      if (wcscmp(reinterpret_cast<PCWSTR>(link), L"options") == 0) {
        DialogBoxW(GetModuleHandleW(nullptr), MAKEINTRESOURCEW(103), window, options);
      } else {
        try {
          const auto file = reinterpret_cast<TempFiles *>(context)->dir / L"LICENSE.txt";
          if (!fs::exists(file)) extract(102, file);
          ShellExecuteW(window, L"open", file.c_str(), nullptr, nullptr, SW_SHOWNORMAL);
        } catch (...) {
          MessageBoxW(window, text(L"无法打开许可协议。", L"Could not open the license."), L"Sunshine", MB_ICONERROR);
        }
      }
    }
    return S_OK;
  }

  bool confirm(fs::path &directory, TempFiles &temp, bool upgrade) {
    const TASKDIALOG_BUTTON buttons[] = {
      {IDOK, upgrade ? text(L"更新", L"Update") : text(L"安装", L"Install")},
      {100, text(L"更改…", L"Change…")}
    };
    wchar_t executable[32768];
    const auto length = GetModuleFileNameW(nullptr, executable, std::size(executable));
    std::wstring footer;
    if (length && length < std::size(executable)) {
      footer = text(L"安装完成后，可以删除\n", L"Once Sunshine is installed, you can delete\n");
      for (DWORD i = 0; i < length; ++i) {
        footer += executable[i];
        // Let Windows wrap long download paths between folders.
        if (executable[i] == L'\\') footer += L'\u200b';
      }
    }
    TASKDIALOGCONFIG dialog{};
    dialog.cbSize = sizeof(dialog);
    dialog.hInstance = GetModuleHandleW(nullptr);
    dialog.pszMainIcon = MAKEINTRESOURCEW(1);
    dialog.dwFlags = TASKDIALOG_FLAGS(TDF_ALLOW_DIALOG_CANCELLATION | TDF_ENABLE_HYPERLINKS);
    dialog.cxWidth = 220;
    dialog.dwCommonButtons = TDCBF_CANCEL_BUTTON;
    dialog.pszWindowTitle = L"Sunshine";
    dialog.pszMainInstruction = upgrade ? text(L"更新此文件夹中的 Sunshine？", L"Update Sunshine in this folder?") :
                                          text(L"把 Sunshine 安装到这个文件夹？", L"Install Sunshine in this folder?");
    dialog.pszFooter = footer.empty() ? nullptr : footer.c_str();
    dialog.cButtons = std::size(buttons);
    dialog.pButtons = buttons;
    dialog.nDefaultButton = IDOK;
    dialog.pfCallback = onDialog;
    dialog.lpCallbackData = reinterpret_cast<LONG_PTR>(&temp);
    for (;;) {
      const auto content = directory.wstring() + text(
        L"\n\n<a href=\"options\">选择组件</a>    <a href=\"license\">许可协议</a>",
        L"\n\n<a href=\"options\">Choose components</a>    <a href=\"license\">License</a>");
      dialog.pszContent = content.c_str();
      int answer = IDCANCEL;
      require(SUCCEEDED(TaskDialogIndirect(&dialog, &answer, nullptr, nullptr)));
      if (answer != 100) return answer == IDOK;
      ComPtr<IFileOpenDialog> picker;
      require(SUCCEEDED(CoCreateInstance(CLSID_FileOpenDialog, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&picker))));
      picker->SetOptions(FOS_PICKFOLDERS | FOS_FORCEFILESYSTEM | FOS_PATHMUSTEXIST);
      picker->SetTitle(text(L"选择 Sunshine 安装位置", L"Choose where to install Sunshine"));
      // First installs usually have a proposed path that doesn't exist yet.
      for (auto parent = directory; !parent.empty(); parent = parent.parent_path()) {
        ComPtr<IShellItem> start;
        if (SUCCEEDED(SHCreateItemFromParsingName(parent.c_str(), nullptr, IID_PPV_ARGS(&start)))) {
          picker->SetFolder(start.Get());
          break;
        }
        if (parent == parent.root_path()) break;
      }
      const auto picked = picker->Show(nullptr);
      if (picked == HRESULT_FROM_WIN32(ERROR_CANCELLED)) continue;
      require(SUCCEEDED(picked));
      ComPtr<IShellItem> item;
      PWSTR selected = nullptr;
      require(SUCCEEDED(picker->GetResult(&item)) && SUCCEEDED(item->GetDisplayName(SIGDN_FILESYSPATH, &selected)));
      fs::path folder(selected);
      CoTaskMemFree(selected);
      if (folder.root_name().wstring().size() != 2 || GetDriveTypeW(folder.root_path().c_str()) == DRIVE_REMOTE) {
        MessageBoxW(nullptr, text(L"请选择本机磁盘上的文件夹。", L"Select a local folder."), L"Sunshine", MB_ICONWARNING);
        continue;
      }
      if (_wcsicmp(folder.filename().c_str(), L"Sunshine") != 0) folder /= L"Sunshine";
      directory = folder;
    }
  }

  std::wstring arguments(const fs::path &dir) {
    std::wstring features = L"application,assets,gui,tools";
    for (const auto &choice : choices) {
      if (choice.selected && wcscmp(choice.key, L"desktopicon") != 0) {
        features += L",";
        features += choice.key;
      }
    }
    return L"/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /RESTARTEXITCODE=3010 /DIR=\"" + dir.wstring() +
           L"\" /TYPE=custom /COMPONENTS=\"" + features + L"\" /TASKS=\"" + (choices[7].selected ? L"desktopicon" : L"") +
           L"\" /LANG=" + text(L"chinesesimplified", L"english");
  }

  DWORD runEngine(TempFiles &temp, const std::wstring &parameters, bool interactive) {
    const auto file = temp.dir / L"Sunshine.Engine.exe";
    extract(101, file);
    SHELLEXECUTEINFOW request{};
    request.cbSize = sizeof(request);
    request.fMask = SEE_MASK_NOCLOSEPROCESS | SEE_MASK_NOASYNC | SEE_MASK_FLAG_NO_UI;
    request.lpVerb = L"runas";
    request.lpFile = file.c_str();
    request.lpParameters = parameters.c_str();
    request.lpDirectory = temp.dir.c_str();
    request.nShow = SW_SHOWNORMAL;
    if (!ShellExecuteExW(&request)) return GetLastError();
    if (!request.hProcess) return ERROR_INVALID_HANDLE;
    ComPtr<IProgressDialog> progress;
    if (interactive && SUCCEEDED(CoCreateInstance(CLSID_ProgressDialog, nullptr, CLSCTX_INPROC_SERVER,
                                                  IID_IProgressDialog, reinterpret_cast<void **>(progress.GetAddressOf())))) {
      progress->SetTitle(L"Sunshine");
      progress->SetLine(1, text(L"正在安装 Sunshine 和所选组件…", L"Installing Sunshine and selected components…"), FALSE, nullptr);
      progress->StartProgressDialog(nullptr, nullptr, PROGDLG_MARQUEEPROGRESS | PROGDLG_NOCANCEL | PROGDLG_NOTIME, nullptr);
    }
    DWORD result = ERROR_INSTALL_FAILURE;
    DWORD signaled = 0;
    if (SUCCEEDED(CoWaitForMultipleHandles(COWAIT_DISPATCH_WINDOW_MESSAGES, INFINITE, 1, &request.hProcess, &signaled)))
      GetExitCodeProcess(request.hProcess, &result);
    CloseHandle(request.hProcess);
    if (progress) progress->StopProgressDialog();
    return result;
  }

  bool openPanel(const fs::path &dir) {
    const auto gui = dir / L"assets/gui/sunshine-gui.exe";
    if (!fs::is_regular_file(gui)) return false;
    return reinterpret_cast<INT_PTR>(ShellExecuteW(nullptr, L"open", gui.c_str(), nullptr, dir.c_str(), SW_SHOWNORMAL)) > 32;
  }

  DWORD run(const wchar_t *commandLine) {
    TempFiles temp;
    // Preserve the command line of unattended upgrades, including quoted paths.
    if (*commandLine) return runEngine(temp, commandLine, false);
    fs::path dir = setting(appKey, L"InstallDir");
    if (dir.empty()) dir = setting(appKey, L"InstallDir", RRF_SUBKEY_WOW6432KEY);
    const bool installed = dir.is_absolute() && fs::is_regular_file(dir / L"sunshine.exe");
    if (installed) {
      const auto version = setting(appKey, L"InstallVersion");
      if (!version.empty() && StrCmpLogicalW(version.c_str(), resourceString(1).c_str()) >= 0 &&
          fs::is_regular_file(dir / L"unins000.exe") && fs::is_regular_file(dir / L"assets/gui/Qt6Core.dll") && openPanel(dir))
        return 0;
      restoreChoices();
    } else {
      PWSTR programFiles = nullptr;
      require(SUCCEEDED(SHGetKnownFolderPath(FOLDERID_ProgramFiles, 0, nullptr, &programFiles)));
      dir = fs::path(programFiles) / L"Sunshine";
      CoTaskMemFree(programFiles);
    }
    if (!confirm(dir, temp, installed)) return ERROR_CANCELLED;
    const auto status = runEngine(temp, arguments(dir), true);
    if (status == 0 || status == 102) {
      if (status == 102)
        MessageBoxW(nullptr, text(L"部分组件安装失败，请在设置的组件页中重试。", L"Retry failed components in Settings."), L"Sunshine", MB_ICONWARNING);
      require(openPanel(dir), ERROR_FILE_NOT_FOUND);
    } else if (status == ERROR_SUCCESS_REBOOT_REQUIRED) {
      MessageBoxW(nullptr, text(L"请重启 Windows 以完成安装。", L"Restart Windows to complete setup."), L"Sunshine", MB_ICONINFORMATION);
    } else if (status != ERROR_CANCELLED) {
      throw std::system_error(status, std::system_category());
    }
    return status;
  }
}

int WINAPI wWinMain(HINSTANCE, HINSTANCE, PWSTR commandLine, int) {
  SetDefaultDllDirectories(LOAD_LIBRARY_SEARCH_SYSTEM32);
  const auto init = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  DWORD status = ERROR_INSTALL_FAILURE;
  try {
    require(SUCCEEDED(init));
    status = run(commandLine);
  } catch (const std::system_error &error) {
    status = error.code().value();
  } catch (const std::exception &) {
    status = ERROR_INSTALL_FAILURE;
  }
  if (SUCCEEDED(init)) CoUninitialize();
  if (!*commandLine && status && status != ERROR_CANCELLED && status != ERROR_SUCCESS_REBOOT_REQUIRED && status != 102) {
    auto message = std::wstring(text(L"Sunshine 安装失败，错误代码 ", L"Sunshine setup failed with code ")) + std::to_wstring(status);
    MessageBoxW(nullptr, message.c_str(), L"Sunshine", MB_ICONERROR);
  }
  return static_cast<int>(status);
}
