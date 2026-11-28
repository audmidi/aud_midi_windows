// @license
// Copyright (c) Audanika
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

// A stand-in for the few Win32 declarations of src/aud_midi_windows.cpp,
// for the compile check of tool/test_native_core.sh on non-Windows hosts.

#pragma once

#include <cstdint>

typedef int32_t HRESULT;
typedef int BOOL;
typedef unsigned char byte;
typedef long long LONGLONG;

typedef union _LARGE_INTEGER {
  struct {
    uint32_t LowPart;
    int32_t HighPart;
  } u;
  LONGLONG QuadPart;
} LARGE_INTEGER;

BOOL QueryPerformanceCounter(LARGE_INTEGER* value);
BOOL QueryPerformanceFrequency(LARGE_INTEGER* value);

typedef uint32_t DWORD;
typedef long LSTATUS;
typedef void* HANDLE;
typedef struct HKEY__* HKEY;
typedef struct HINSTANCE__* HMODULE;

#define HKEY_LOCAL_MACHINE ((HKEY)(uintptr_t)0x80000002)
#define ERROR_SUCCESS 0L
#define RRF_RT_REG_SZ 0x00000002
#define LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR 0x00000100
#define LOAD_LIBRARY_SEARCH_DEFAULT_DIRS 0x00001000
#define INVALID_FILE_ATTRIBUTES ((DWORD)-1)
#define FILE_ATTRIBUTE_DIRECTORY 0x00000010

LSTATUS RegGetValueW(HKEY key, const wchar_t* sub_key, const wchar_t* value,
                     DWORD flags, DWORD* type, void* data, DWORD* size);
HMODULE LoadLibraryExW(const wchar_t* file, HANDLE file_handle, DWORD flags);
DWORD GetFileAttributesW(const wchar_t* file);

#define FAILED(hr) (((HRESULT)(hr)) < 0)
#define SUCCEEDED(hr) (((HRESULT)(hr)) >= 0)
