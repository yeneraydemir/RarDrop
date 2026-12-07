// bridge.cpp — implementation of CUnrar.h on top of the UnRAR DLL API.
//
// The UnRAR library itself lives untouched in ./unrar (see unrar/license.txt).

#include "unrar/rar.hpp"
#include "include/CUnrar.h"

#include <string>
#include <vector>

struct CUnrarArchive {
    HANDLE handle = nullptr;
    CUnrarCallbacks callbacks{};
    std::vector<wchar_t> nameBuffer;   // FileNameEx buffer for very long names
    std::string currentPath;           // UTF-8 path of the last header
    RARHeaderDataEx header{};
};

static std::string toUtf8(const wchar_t *src) {
    if (src == nullptr) return std::string();
    std::wstring w(src);
    std::string out;
    WideToUtf(w, out);
    return out;
}

static std::wstring toWide(const char *src) {
    std::wstring out;
    if (src != nullptr) UtfToWide(src, out);
    return out;
}

// Windows FILETIME (100ns ticks since 1601-01-01) -> Unix seconds.
static int64_t filetimeToUnix(unsigned int low, unsigned int high) {
    uint64_t ft = ((uint64_t)high << 32) | low;
    if (ft == 0) return 0;
    return (int64_t)(ft / 10000000ULL) - 11644473600LL;
}

static int CALLBACK unrarCallback(UINT msg, LPARAM userData, LPARAM p1, LPARAM p2) {
    CUnrarArchive *archive = reinterpret_cast<CUnrarArchive *>(userData);
    if (archive == nullptr) return 1;
    CUnrarCallbacks &cb = archive->callbacks;

    switch (msg) {
        case UCM_PROCESSDATA:
            if (cb.onData != nullptr && cb.onData(cb.context, (int64_t)p2) != 0) return -1;
            return 1;

        case UCM_NEEDPASSWORDW: {
            if (cb.onPassword == nullptr) return -1;
            char utf8[MAXPASSWORD * 4];
            memset(utf8, 0, sizeof(utf8));
            if (cb.onPassword(cb.context, utf8, (int)sizeof(utf8)) == 0) return -1;
            wchar_t *dest = reinterpret_cast<wchar_t *>(p1);
            size_t destSize = (size_t)p2;
            std::wstring w = toWide(utf8);
            memset(utf8, 0, sizeof(utf8));
            size_t n = std::min(w.size(), destSize - 1);
            wmemcpy(dest, w.data(), n);
            dest[n] = 0;
            std::fill(w.begin(), w.end(), L'\0');
            return 1;
        }
        case UCM_NEEDPASSWORD:
            // Only the wide-char request is supported; ANSI request is a fallback we decline.
            return -1;

        case UCM_CHANGEVOLUMEW: {
            std::string path = toUtf8(reinterpret_cast<wchar_t *>(p1));
            int missing = (p2 == RAR_VOL_ASK) ? 1 : 0;
            if (cb.onVolume != nullptr) {
                return cb.onVolume(cb.context, path.c_str(), missing) != 0 ? 1 : -1;
            }
            return missing ? -1 : 1;
        }
        case UCM_CHANGEVOLUME:
            return p2 == RAR_VOL_ASK ? -1 : 1;

        case UCM_LARGEDICT:
            // Allow archives that use large dictionaries (RAR 7 up to 64 GB).
            return 1;
    }
    return 1;
}

extern "C" {

CUnrarArchive *cunrar_open(const char *utf8Path,
                           CUnrarOpenMode mode,
                           const CUnrarCallbacks *callbacks,
                           CUnrarArchiveFlags *outFlags,
                           int *outResult) {
    CUnrarArchive *archive = new (std::nothrow) CUnrarArchive();
    if (archive == nullptr) {
        if (outResult) *outResult = CUNRAR_NO_MEMORY;
        return nullptr;
    }
    if (callbacks != nullptr) archive->callbacks = *callbacks;
    archive->nameBuffer.assign(32768, 0);

    std::wstring widePath = toWide(utf8Path);

    RAROpenArchiveDataEx data{};
    data.ArcNameW = const_cast<wchar_t *>(widePath.c_str());
    data.OpenMode = (mode == CUNRAR_MODE_EXTRACT) ? RAR_OM_EXTRACT : RAR_OM_LIST;
    data.Callback = unrarCallback;
    data.UserData = (LPARAM)archive;

    archive->handle = RAROpenArchiveEx(&data);
    if (archive->handle == nullptr || data.OpenResult != ERAR_SUCCESS) {
        if (outResult) *outResult = data.OpenResult != 0 ? (int)data.OpenResult : CUNRAR_EOPEN;
        if (archive->handle != nullptr) RARCloseArchive(archive->handle);
        delete archive;
        return nullptr;
    }

    if (outFlags != nullptr) {
        unsigned int f = data.Flags;
        outFlags->isVolume            = (f & ROADF_VOLUME) != 0;
        outFlags->isFirstVolume       = (f & ROADF_FIRSTVOLUME) != 0;
        outFlags->isSolid             = (f & ROADF_SOLID) != 0;
        outFlags->hasEncryptedHeaders = (f & ROADF_ENCHEADERS) != 0;
        outFlags->hasComment          = (f & ROADF_COMMENT) != 0;
        outFlags->hasRecoveryRecord   = (f & ROADF_RECOVERY) != 0;
        outFlags->isLocked            = (f & ROADF_LOCK) != 0;
        outFlags->newVolumeNaming     = (f & ROADF_NEWNUMBERING) != 0;
    }
    if (outResult) *outResult = CUNRAR_OK;
    return archive;
}

int cunrar_read_header(CUnrarArchive *archive, CUnrarEntry *outEntry) {
    if (archive == nullptr || archive->handle == nullptr) return CUNRAR_UNKNOWN;

    RARHeaderDataEx &h = archive->header;
    memset(&h, 0, sizeof(h));
    std::fill(archive->nameBuffer.begin(), archive->nameBuffer.end(), 0);
    h.FileNameEx = archive->nameBuffer.data();
    h.FileNameExSize = (unsigned int)archive->nameBuffer.size();

    int result = RARReadHeaderEx(archive->handle, &h);
    if (result != ERAR_SUCCESS) return result;

    const wchar_t *name = (h.FileNameEx != nullptr && h.FileNameEx[0] != 0) ? h.FileNameEx : h.FileNameW;
    archive->currentPath = toUtf8(name);

    if (outEntry != nullptr) {
        memset(outEntry, 0, sizeof(*outEntry));
        outEntry->path = const_cast<char *>(archive->currentPath.c_str());
        outEntry->packedSize   = ((uint64_t)h.PackSizeHigh << 32) | h.PackSize;
        outEntry->unpackedSize = ((uint64_t)h.UnpSizeHigh << 32) | h.UnpSize;
        outEntry->crc = h.FileCRC;
        outEntry->attributes = h.FileAttr;
        outEntry->hostOS = h.HostOS;
        outEntry->method = h.Method;
        outEntry->version = h.UnpVer;
        outEntry->dictionarySize = (uint64_t)h.DictSize * 1024ULL;
        outEntry->modifiedUnix = filetimeToUnix(h.MtimeLow, h.MtimeHigh);
        outEntry->isDirectory = (h.Flags & RHDF_DIRECTORY) != 0;
        outEntry->isEncrypted = (h.Flags & RHDF_ENCRYPTED) != 0;
        outEntry->isSolid = (h.Flags & RHDF_SOLID) != 0;
        outEntry->continuesFromPrevious = (h.Flags & RHDF_SPLITBEFORE) != 0;
        outEntry->continuesInNext = (h.Flags & RHDF_SPLITAFTER) != 0;
        outEntry->isLink = h.RedirType != 0;
    }
    return CUNRAR_OK;
}

int cunrar_process(CUnrarArchive *archive, CUnrarOperation operation, const char *destinationDirectory) {
    if (archive == nullptr || archive->handle == nullptr) return CUNRAR_UNKNOWN;
    int op = RAR_SKIP;
    if (operation == CUNRAR_OP_TEST) op = RAR_TEST;
    if (operation == CUNRAR_OP_EXTRACT) op = RAR_EXTRACT;

    if (op == RAR_EXTRACT && destinationDirectory != nullptr) {
        std::wstring dest = toWide(destinationDirectory);
        return RARProcessFileW(archive->handle, op, const_cast<wchar_t *>(dest.c_str()), nullptr);
    }
    return RARProcessFileW(archive->handle, op, nullptr, nullptr);
}

void cunrar_close(CUnrarArchive *archive) {
    if (archive == nullptr) return;
    if (archive->handle != nullptr) RARCloseArchive(archive->handle);
    delete archive;
}

int cunrar_dll_version(void) {
    return RARGetDllVersion();
}

} // extern "C"
