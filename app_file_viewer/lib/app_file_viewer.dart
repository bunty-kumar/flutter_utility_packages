library;

// Main viewer
export 'src/viewer/app_file_viewer.dart'
    show
        AppFileViewer,
        AppFileViewerState,
        AppFileViewerStatus,
        AppFileLoadingInfo,
        AppFileLoadingBuilder,
        AppFileErrorBuilder,
        AppFileResolvedCallback;

// Sources
export 'src/models/app_file_source.dart'
    show
        AppFileSource,
        AppLocalFileSource,
        AppPathFileSource,
        AppNetworkFileSource,
        AppMemoryFileSource;

// Types
export 'src/models/app_file_type.dart' show AppFileType;

// Configuration
export 'src/models/app_file_config.dart'
    show AppFileConfig, AppImageConfig, AppSpreadsheetConfig;

// Resolved file + resolver
//
// Exposed intentionally so advanced users can:
// - pre-resolve files
// - reuse one resolver
// - inspect resolved metadata
// - receive ResolvedAppFile in onResolved
export 'src/services/file_resolver.dart'
    show
        AppFileResolver,
        AppFileResolverException,
        ResolvedAppFile,
        AppDownloadProgress;

// Spreadsheet controller
//
// Exposed for advanced controlled spreadsheet usage.
export 'src/controllers/spreadsheet_controller.dart'
    show
        SpreadsheetController,
        SpreadsheetControllerState,
        SpreadsheetLoadStatus;

// Spreadsheet data
export 'src/models/spreadsheet_data.dart'
    show SpreadsheetData, SpreadsheetSheet;
