// CUnrar.h — a small, Swift-friendly C API over the official UnRAR library.
//
// The UnRAR DLL API (dll.hpp) uses packed structs, wchar_t buffers and
// Windows-style macros. This header exposes plain, naturally aligned C types
// with UTF-8 strings so Swift can import it cleanly.

#ifndef CUNRAR_H
#define CUNRAR_H

#include <stdint.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Result codes (mirror ERAR_* values from dll.hpp).
typedef enum {
    CUNRAR_OK               = 0,
    CUNRAR_END_ARCHIVE      = 10,
    CUNRAR_NO_MEMORY        = 11,
    CUNRAR_BAD_DATA         = 12,
    CUNRAR_BAD_ARCHIVE      = 13,
    CUNRAR_UNKNOWN_FORMAT   = 14,
    CUNRAR_EOPEN            = 15,
    CUNRAR_ECREATE          = 16,
    CUNRAR_ECLOSE           = 17,
    CUNRAR_EREAD            = 18,
    CUNRAR_EWRITE           = 19,
    CUNRAR_SMALL_BUF        = 20,
    CUNRAR_UNKNOWN          = 21,
    CUNRAR_MISSING_PASSWORD = 22,
    CUNRAR_EREFERENCE       = 23,
    CUNRAR_BAD_PASSWORD     = 24,
    CUNRAR_LARGE_DICT       = 25,
    CUNRAR_USER_LIMIT       = 26,
} CUnrarResult;

typedef enum {
    CUNRAR_MODE_LIST    = 0,
    CUNRAR_MODE_EXTRACT = 1,
} CUnrarOpenMode;

typedef enum {
    CUNRAR_OP_SKIP    = 0,
    CUNRAR_OP_TEST    = 1,
    CUNRAR_OP_EXTRACT = 2,
} CUnrarOperation;

/// Archive-level flags.
typedef struct {
    int isVolume;
    int isFirstVolume;
    int isSolid;
    int hasEncryptedHeaders;
    int hasComment;
    int hasRecoveryRecord;
    int isLocked;
    int newVolumeNaming;
} CUnrarArchiveFlags;

/// Callbacks invoked synchronously on the thread that calls into the archive.
/// Every function pointer may be NULL.
typedef struct {
    void *context;
    /// Called while data is being unpacked. Return 0 to continue, non-zero to cancel.
    int (*onData)(void *context, int64_t byteCount);
    /// Asked when a password is required. Write a NUL-terminated UTF-8 password
    /// into `buffer` and return 1, or return 0 to abort.
    int (*onPassword)(void *context, char *buffer, int bufferSize);
    /// `missing` is 1 when the volume could not be found (return 0 to abort),
    /// 0 when unpacking simply moved on to the next volume.
    int (*onVolume)(void *context, const char *volumePath, int missing);
} CUnrarCallbacks;

/// One entry (file header) of the archive.
typedef struct {
    char    *path;            ///< UTF-8 path inside the archive (owned by the handle, valid until the next read).
    uint64_t packedSize;
    uint64_t unpackedSize;
    uint32_t crc;
    uint32_t attributes;
    uint32_t hostOS;
    uint32_t method;
    uint32_t version;
    uint64_t dictionarySize;
    int64_t  modifiedUnix;    ///< Seconds since 1970; 0 if unknown.
    int      isDirectory;
    int      isEncrypted;
    int      isSolid;
    int      continuesFromPrevious;
    int      continuesInNext;
    int      isLink;
} CUnrarEntry;

typedef struct CUnrarArchive CUnrarArchive;

/// Opens an archive. Returns NULL on failure and stores the error in `outResult`.
CUnrarArchive *cunrar_open(const char *utf8Path,
                           CUnrarOpenMode mode,
                           const CUnrarCallbacks *callbacks,
                           CUnrarArchiveFlags *outFlags,
                           int *outResult);

/// Reads the next entry header. Returns CUNRAR_OK, CUNRAR_END_ARCHIVE or an error.
int cunrar_read_header(CUnrarArchive *archive, CUnrarEntry *outEntry);

/// Processes the entry just read. `destinationDirectory` (UTF-8) is only used for extraction.
int cunrar_process(CUnrarArchive *archive, CUnrarOperation operation, const char *destinationDirectory);

/// Closes the archive and frees the handle.
void cunrar_close(CUnrarArchive *archive);

/// Version of the bundled UnRAR DLL API.
int cunrar_dll_version(void);

#ifdef __cplusplus
}
#endif

#endif /* CUNRAR_H */
