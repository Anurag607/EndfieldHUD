#include "modules/reader_localization.hpp"

namespace endfield::modules {
std::string readerTranslation(const core::TranslationEntry& e, core::Language language) {
    switch (language) {
    case core::Language::simplifiedChinese: return std::string(e.simplifiedChinese);
    case core::Language::traditionalChinese: return std::string(e.traditionalChinese);
    case core::Language::japanese: return std::string(e.japanese);
    case core::Language::korean: return std::string(e.korean);
    default: return std::string(e.english);
    }
}

// Sources/ReaderZIP.swift ReaderError.errorDescription.
ReaderErrorText readerErrorText(ReaderErrorCode code) noexcept {
    switch (code) {
    case ReaderErrorCode::unsupported: return {"Choose a PDF, EPUB or TXT book", "Choose a PDF, EPUB or TXT book"};
    case ReaderErrorCode::invalidArchive: return {"This EPUB archive is damaged or unsafe", "This EPUB archive is damaged or unsafe"};
    case ReaderErrorCode::tooLarge: return {"This book exceeds the reader's safety limits", "This book exceeds the reader's safety limits"};
    case ReaderErrorCode::unavailable: return {"The original book is unavailable. Choose it again", "The original book is unavailable. Choose it again"};
    case ReaderErrorCode::encrypted: return {"Encrypted books are not supported", "Encrypted books are not supported"};
    case ReaderErrorCode::changedOnDisk: return {"The reader library changed on disk. Restart the app before saving", "The reader library changed on disk. Restart the app before saving"};
    case ReaderErrorCode::invalidBook: break;
    }
    return {"This book could not be read", "This book could not be read"};
}

std::string readerErrorMessage(ReaderErrorCode code, core::Language language) {
    const auto text = readerErrorText(code);
    return core::localized(text.english, text.simplified, language);
}

std::string readerImportFailure(std::exception_ptr error, core::Language language) {
    try {
        if (error) std::rethrow_exception(error);
    } catch (const ReaderError& e) {
        return readerErrorMessage(e.code(), language);
    } catch (...) {
    }
    return readerTranslation(core::selectedFilesUnopened, language);
}
} // namespace endfield::modules
