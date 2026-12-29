import '../../../../CommonWidgets/core/network/user_agent_http_client.dart';
import 'package:mobo_attendance/CommonWidgets/globals.dart';
import 'package:mobo_attendance/CommonWidgets/core/network/odoo_server_database.dart';
import 'dart:async';
import 'dart:convert';

import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';
import 'package:mobo_attendance/Profile/configuration/pages/SwitchAccount/switch_credentials_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../LoginPages/login/models/session_model.dart';
import '../../../../LoginPages/login/services/network_service.dart';
import '../../../../MainScreens/AppBars/pages/common_app_bar.dart';

/// First step of multi-account setup: enter Odoo server URL and select database.
///
/// Features:
/// - Auto-detects protocol (http/https) and tries both if not specified
/// - Debounced URL input → fetches available databases
/// - URL history with suggestions + preserved database/username
/// - Manual database input fallback if auto-detection fails
/// - Clean dark/light theme + background image
/// - Navigates to credentials screen on valid URL + database
class ServerUrlScreen extends StatefulWidget {
  final String serverUrl;
  final String database;
  final SessionModel session;

  const ServerUrlScreen({
    super.key,
    required this.serverUrl,
    required this.database,
    required this.session,
  });

  @override
  State<ServerUrlScreen> createState() => _ServerUrlScreenState();
}

class _ServerUrlScreenState extends State<ServerUrlScreen> {
  final TextEditingController _urlController = TextEditingController();
  final FocusNode _urlFocusNode = FocusNode();
  String _url = '';
  List<String> _urlSuggestions = [];
  Map<String, Map<String, String>> _urlHistory = {};
  List<String> _databases = [];
  String? _selectedDatabase;
  bool _isLoading = false;
  String? _errorMessage;
  bool _showManualDbInput = false;

  /// The server hides its database list but picks its own database, or this
  /// device remembers the one last signed into on it: the field is hidden.
  bool _serverPicksDatabase = false;
  bool _usesRememberedDatabase = false;
  bool get _databaseHidden => _serverPicksDatabase || _usesRememberedDatabase;
  bool _hideHistorySuggestions = false;
  final TextEditingController _manualDbController = TextEditingController();
  Timer? _debounce;
  String selectedProtocol = 'https://';
  bool showError = false;
  String? _workingProtocol;

  final NetworkService _networkService = NetworkService();

  @override
  void initState() {
    super.initState();
    _manualDbController.addListener(() {
      setState(() {});
    });
    _loadUrlHistory();
    _prefillData();
  }

  @override
  void dispose() {
    _manualDbController.dispose();
    _urlFocusNode.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  /// Initializes form fields with widget-provided server URL and database.
  ///
  /// - Splits protocol from URL and updates text controller
  /// - Fetches available databases from server
  /// - Auto-selects database if it exists, else enables manual input
  /// - Calls `setState()` to reflect changes
  Future<void> _prefillData() async {
    if (widget.serverUrl.isEmpty) return;

    String url = widget.serverUrl.trim();

    // Detect protocol
    if (url.startsWith('http://')) {
      selectedProtocol = 'http://';
      url = url.replaceFirst('http://', '');
    } else if (url.startsWith('https://')) {
      selectedProtocol = 'https://';
      url = url.replaceFirst('https://', '');
    }

    _url = url;
    _urlController.text = url;

    // Fetch DB list
    await _fetchDatabaseList(url);

    if (widget.database.isNotEmpty && !_databaseHidden) {
      if (_databases.contains(widget.database)) {
        _selectedDatabase = widget.database;
        _showManualDbInput = false;
      } else {
        _showManualDbInput = true;
        _manualDbController.text = widget.database;
      }
    }

    setState(() {});
  }

  /// Loads saved URL history from SharedPreferences
  Future<void> _loadUrlHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final urls = prefs.getStringList('urlHistory') ?? [];
    _urlSuggestions.clear();
    _urlHistory.clear();
    for (String entry in urls) {
      try {
        final decoded = jsonDecode(entry);
        final url = decoded['url'] ?? '';
        final protocol = decoded['protocol'] ?? 'https://';
        final fullUrl = '$protocol$url';
        _urlSuggestions.add(fullUrl);
        _urlHistory[fullUrl] = {
          'db': decoded['db'] ?? '',
          'username': decoded['username'] ?? '',
        };
      } catch (_) {
        if (entry.isNotEmpty) {
          _urlSuggestions.add(entry);
          _urlHistory[entry] = {'db': '', 'username': '', 'password': ''};
        }
      }
    }

    // Remove duplicates
    _urlSuggestions = _urlSuggestions.toSet().toList();
    setState(() {});
  }

  /// Saves current URL + database + username to history (most recent first, max 10)
  Future<void> saveUrlHistory({
    required String protocol,
    required String url,
    required String database,
    required String username,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> history = prefs.getStringList('urlHistory') ?? [];
    String finalProtocol = protocol;
    String finalUrl = url.trim();

    // Normalize URL (remove protocol if present)
    if (finalUrl.startsWith('https://')) {
      finalProtocol = 'https';
      finalUrl = finalUrl.replaceFirst('https://', '');
    } else if (finalUrl.startsWith('http://')) {
      finalProtocol = 'http';
      finalUrl = finalUrl.replaceFirst('http://', '');
    }
    final entry = jsonEncode({
      'protocol': finalProtocol,
      'url': finalUrl,
      'db': database,
      'username': username,
    });

    // Remove old entry for same URL/protocol
    history.removeWhere((e) {
      final d = jsonDecode(e);
      return d['url'] == finalUrl && d['protocol'] == finalProtocol;
    });

    // Insert at beginning (most recent)
    history.insert(0, entry);

    // Keep only last 10
    await prefs.setStringList('urlHistory', history.take(10).toList());
  }

  /// Debounced handler for URL input changes
  Future<void> _handleUrlChanged(String value) async {
    setState(() {
      _isLoading = true;
    });
    final timer = Future.delayed(const Duration(seconds: 2));

    // Wait for user to stop typing
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(seconds: 1), () async {
      final url = value.trim();
      if (url.isNotEmpty) {
        await _fetchDatabaseList(url);
        await timer;

        setState(() {
          _url = value;
          _isLoading = false;
        });
      } else {
        setState(() {
          _databases = [];
          _selectedDatabase = null;
          _isLoading = false;
        });
      }
    });
  }

  /// Attempts to fetch list of databases from the given server URL.
  ///
  /// Tries both http/https if protocol not specified.
  /// Falls back to manual input if auto-detection fails.
  Future<void> _fetchDatabaseList(String url) async {
    try {
      setState(() {
        _isLoading = true;
        _databases.clear();
        _errorMessage = null;
        _workingProtocol = null;
        _showManualDbInput = false;
        _serverPicksDatabase = false;
        _usesRememberedDatabase = false;
      });

      String rawUrl = url;
      final match = RegExp(
        r'^(https?://)',
        caseSensitive: false,
      ).firstMatch(rawUrl);

      List<String> protocolsToTry = [];
      String host;

      if (match != null) {
        String detectedProtocol = match.group(1)!.toLowerCase();
        protocolsToTry = [detectedProtocol];
        host = rawUrl.substring(detectedProtocol.length);
      } else {
        host = rawUrl;
        protocolsToTry = [selectedProtocol];
        // Try the opposite protocol as fallback
        protocolsToTry.add(
          selectedProtocol == 'https://' ? 'http://' : 'https://',
        );
      }

      bool success = false;
      dynamic lastError;

      for (String protocol in protocolsToTry) {
        try {
          final dbList = await _networkService.fetchDatabaseList(
            '$protocol$host',
          );
          if (dbList.isNotEmpty) {
            setState(() {
              _databases = dbList.toSet().toList();
              _workingProtocol = protocol;
              selectedProtocol = protocol;
              _errorMessage = null;
              if (dbList.length == 1) {
                _selectedDatabase = dbList.first;
              }
            });
            success = true;
            break;
          } else {
            // Empty list but connection worked: the server hides its list.
            await _settleHiddenDatabase(host, protocol);
            success = true;
            break;
          }
        } catch (error) {
          // Handle known Odoo error responses
          if (error is Map && error.containsKey('data')) {
            await _settleHiddenDatabase(host, protocol);
            success = true;
            break;
          }
          lastError = error;
        }
      }
      if (!success) {
        setState(() {
          _databases = [];
          _selectedDatabase = null;
          showError = true;
          _showManualDbInput = false;
          _errorMessage = _formatLoginError(lastError);
          _workingProtocol = null;
        });
      }
    } catch (e) {
      setState(() {
        showError = true;
        _errorMessage = _formatLoginError(e);
        _databases = [];
        _selectedDatabase = null;
        _showManualDbInput = false;
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// The server refused (or emptied) its database list (`list_db = False`).
  ///
  /// Settles the database without asking: the server's own (`db_name` /
  /// single-match `dbfilter`), else the one last signed into on it from this
  /// device, else manual entry as before.
  Future<void> _settleHiddenDatabase(String host, String protocol) async {
    final fullUrl = '$protocol$host';
    final picks = await OdooServerDatabase.serverPicksDatabase(
      fullUrl,
      client: UserAgentHttpClient(),
    );
    final remembered = picks
        ? null
        : await OdooServerDatabase.rememberedDatabase(fullUrl);
    if (!mounted) return;
    setState(() {
      _workingProtocol = protocol;
      selectedProtocol = protocol;
      _databases = [];
      _errorMessage = null;
      _serverPicksDatabase = picks;
      _usesRememberedDatabase = remembered != null;
      _selectedDatabase = picks ? '' : remembered;
      _showManualDbInput = !picks && remembered == null;
    });
  }

  /// Maps raw errors to user-friendly messages
  String _formatLoginError(dynamic error) {
    final errorStr = error.toString().toLowerCase();

    if (errorStr.contains('html instead of json') ||
        errorStr.contains('formatexception')) {
      return 'Server configuration issue. This may not be an Odoo server or the URL is incorrect.';
    } else if (errorStr.contains('invalid login') ||
        errorStr.contains('wrong credentials')) {
      return 'Incorrect email or password. Please check your login credentials.';
    } else if (errorStr.contains('user not found') ||
        errorStr.contains('no such user')) {
      return 'User account not found. Please check your email address or contact your administrator.';
    } else if (errorStr.contains('database') &&
        errorStr.contains('not found')) {
      return 'Selected database is not available. Please choose a different database.';
    } else if (errorStr.contains('network') || errorStr.contains('socket')) {
      return 'Network connection failed. Please check your internet connection.';
    } else if (errorStr.contains('timeout')) {
      return 'Connection timed out. The server may be slow or unreachable.';
    } else if (errorStr.contains('unauthorized') || errorStr.contains('403')) {
      return 'Access denied. Your account may not have permission to access this database.';
    } else if (errorStr.contains('server') || errorStr.contains('500')) {
      return 'Server error occurred. Please try again later or contact your administrator.';
    } else if (errorStr.contains('ssl') || errorStr.contains('certificate')) {
      return 'SSL connection failed. Try using HTTP instead of HTTPS.';
    } else if (errorStr.contains('connection refused')) {
      return 'Server is not responding. Please verify the server URL and try again.';
    } else if (errorStr.contains('connection terminated during handshake')) {
      return 'Secure connection failed. The server may not support HTTPS or has an invalid SSL certificate. Try switching to HTTP or contact your administrator.';
    } else {
      return 'Network error occurred. Please check your internet connection and server URL';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return WillPopScope(
      onWillPop: () async {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => CommonAppBar()),
        );
        return false;
      },
      child: Scaffold(
        body: Stack(
          children: [
            // Background image with dark/light overlay
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[950] : Colors.grey[50],
                  image: DecorationImage(
                    image: const AssetImage("assets/background.png"),
                    fit: BoxFit.cover,
                    colorFilter: ColorFilter.mode(
                      isDark
                          ? Colors.black.withOpacity(1)
                          : Colors.white.withOpacity(1),
                      BlendMode.dstATop,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              child: SafeArea(
                bottom: false,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _isLoading
                        ? null
                        : () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => CommonAppBar(),
                              ),
                            );
                          },
                    borderRadius: BorderRadius.circular(32),
                    child: Container(
                      height: 64,
                      width: 64,
                      alignment: Alignment.center,
                      child: Icon(
                        HugeIcons.strokeRoundedArrowLeft01,
                        color: _isLoading ? Colors.white54 : Colors.white,
                        size: 24,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Logo + app name at top
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(top: 40),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset(
                      'assets/attendance-icon.png',
                      fit: BoxFit.fitWidth,
                      height: 30,
                      width: 30,
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(
                          HugeIcons.strokeRoundedTask01,
                          color: Color(0xFFC03355),
                          size: 20,
                        );
                      },
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'mobo attendance',
                      style: TextStyle(
                        fontFamily: 'Yaro',
                        fontWeight: FontWeight.w400,
                        color: Colors.white,
                        fontSize: 24,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Main form content
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(height: 20),
                        const SizedBox(height: 45),
                        Align(
                          alignment: Alignment.center,
                          child: Text(
                            "Add Account",
                            style: GoogleFonts.montserrat(
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                              fontSize: 25,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Enter your server details to continue',
                          style: GoogleFonts.manrope(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 30),
                        _UrlInputField(
                          controller: _urlController,
                          fieldFocusNode: _urlFocusNode,
                          protocol: selectedProtocol,
                          url: _url,
                          isLoading: _isLoading,
                          urlSuggestions: _urlSuggestions,
                          urlHistory: _urlHistory,
                          hideHistorySuggestions: _hideHistorySuggestions,
                          onUrlChanged: _handleUrlChanged,
                          onProtocolChanged: (value) {
                            if (value == null) return;
                            setState(() => selectedProtocol = value);
                            if (_url.isNotEmpty) _handleUrlChanged(_url);
                          },
                          onDatabaseSelected: (db) {
                            setState(() => _selectedDatabase = db);
                          },
                        ),
                        const SizedBox(height: 16),
                        if (_showManualDbInput && !_databaseHidden)
                          _buildManualDbInput(),
                        if (!_showManualDbInput &&
                            !_databaseHidden &&
                            _databases.isNotEmpty)
                          _DatabaseDropdown(
                            databases: _databases,
                            selectedDatabase: _selectedDatabase,
                            onDatabaseChanged: (db) =>
                                setState(() => _selectedDatabase = db),
                          ),
                        if (showError) ...[
                          if (_errorMessage != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(
                                _errorMessage!,
                                style: GoogleFonts.manrope(color: Colors.white),
                              ),
                            ),
                        ],
                        const SizedBox(height: 30),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton(
                            onPressed:
                                (!_databaseHidden &&
                                    ((_databases.isEmpty &&
                                            !_showManualDbInput) ||
                                        (_showManualDbInput &&
                                            _manualDbController.text.isEmpty) ||
                                        (!_showManualDbInput &&
                                            _selectedDatabase == null)))
                                ? null
                                : () async {
                                    setState(() {
                                      showError = true;
                                    });
                                    var url = _url.trim();
                                    url = url.replaceFirst(
                                      RegExp(r'^https?://'),
                                      '',
                                    );
                                    String finalDb = _showManualDbInput
                                        ? _manualDbController.text.trim()
                                        : (_selectedDatabase ?? '');
                                    // A server that picks its own database is
                                    // given none: it is read back at sign-in.
                                    if (finalDb.isEmpty &&
                                        !_serverPicksDatabase) {
                                      setState(
                                        () => _errorMessage =
                                            "Database name is required",
                                      );
                                      return;
                                    }
                                    if (_urlHistory.containsKey(url)) {
                                      final entry = _urlHistory[url]!;

                                      if (!_showManualDbInput &&
                                          !_databaseHidden &&
                                          (_selectedDatabase == null ||
                                              _selectedDatabase!.isEmpty)) {
                                        finalDb = entry['db'] ?? "";
                                      }
                                    }

                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => SwitchCredentialsScreen(
                                          serverUrl: url,
                                          database: finalDb,
                                          protocol:
                                              _workingProtocol ??
                                              selectedProtocol,
                                          urlInput: _url,
                                          session: widget.session,
                                        ),
                                      ),
                                    );
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.black,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              elevation: 0,
                            ),
                            child: _isLoading
                                ? Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        'Checking',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      LoadingAnimationWidget.staggeredDotsWave(
                                        color: Colors.white,
                                        size: 28,
                                      ),
                                    ],
                                  )
                                : const Text(
                                    'Next',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Manual database name input field (shown when auto-detection fails)
  Widget _buildManualDbInput() {
    return TextFormField(
      controller: _manualDbController,
      validator: (value) {
        if (value == null || value.trim().isEmpty)
          return 'Database name is required';
        return null;
      },
      decoration: InputDecoration(
        hintText: 'Enter Database Name',
        hintStyle: GoogleFonts.manrope(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: Colors.black.withOpacity(.4),
        ),
        prefixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 6),
            Icon(Icons.storage, size: 20, color: Colors.black54),
            const SizedBox(width: 12),
          ],
        ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 14,
          minHeight: 20,
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

/// Custom URL input field with:
/// - Protocol selector (http/https)
/// - Autocomplete suggestions from history
/// - Loading indicator during database fetch
/// - Debounced change handling
class _UrlInputField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode fieldFocusNode;
  final String protocol;
  final String url;
  final bool isLoading;
  final List<String> urlSuggestions;
  final Map<String, Map<String, String>> urlHistory;
  final void Function(String) onUrlChanged;
  final void Function(String?) onProtocolChanged;
  final void Function(String) onDatabaseSelected;
  final bool hideHistorySuggestions;

  const _UrlInputField({
    required this.controller,
    required this.fieldFocusNode,
    required this.protocol,
    required this.url,
    required this.isLoading,
    required this.urlSuggestions,
    required this.urlHistory,
    required this.onUrlChanged,
    required this.onProtocolChanged,
    required this.onDatabaseSelected,
    required this.hideHistorySuggestions,
  });

  @override
  Widget build(BuildContext context) {
    final validProtocols = ['http://', 'https://'];
    String stripProtocol(String value) =>
        value.replaceFirst(RegExp(r'^https?://', caseSensitive: false), '');

    return RawAutocomplete<String>(
      // Without this, RawAutocomplete creates its own internal controller
      // instead of listening to the one actually bound to the visible
      // field below, so it never sees what the user types and options
      // never populate. RawAutocomplete requires focusNode and
      // textEditingController to be supplied together.
      textEditingController: controller,
      focusNode: fieldFocusNode,
      displayStringForOption: stripProtocol,
      optionsBuilder: (value) {
        if (hideHistorySuggestions) return const Iterable<String>.empty();

        final input = value.text.trim().toLowerCase();
        if (input.isEmpty) return urlSuggestions;
        if (urlSuggestions.any(
          (u) => stripProtocol(u).toLowerCase() == input,
        )) {
          return const Iterable<String>.empty();
        }
        return urlSuggestions.where(
          (u) => stripProtocol(u).toLowerCase().contains(input),
        );
      },

      onSelected: (selection) {
        onUrlChanged(selection);
        final entry = urlHistory[selection];
        if (entry != null && entry['db']?.isNotEmpty == true) {
          onDatabaseSelected(entry['db']!);
        }
        FocusScope.of(context).unfocus();
      },

      fieldViewBuilder: (context, ctrl, focusNode, onSubmitted) {
        return TextFormField(
          controller: controller,
          focusNode: focusNode,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Server address is required';
            }
            return null;
          },
          onChanged: (v) {
            onUrlChanged(v);
            final trimmed = v.trim().toLowerCase();
            if (trimmed.isNotEmpty &&
                urlSuggestions.any(
                  (u) => stripProtocol(u).toLowerCase() == trimmed,
                )) {
              focusNode.unfocus();
            }
          },
          style: GoogleFonts.manrope(
            color: Colors.black,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            hintText: "Enter Server Address",
            hintStyle: GoogleFonts.manrope(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Colors.black.withOpacity(.4),
            ),
            prefixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(width: 8),
                const Icon(Icons.dns, size: 20, color: Colors.black54),
                SizedBox(width: 10),
                DropdownButtonHideUnderline(
                  child: DropdownButton2<String>(
                    value: validProtocols.contains(protocol)
                        ? protocol
                        : 'https://',
                    isExpanded: false,
                    items: validProtocols
                        .map(
                          (p) => DropdownMenuItem(
                            value: p,
                            child: Text(
                              p,
                              style: GoogleFonts.manrope(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: Colors.black,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: onProtocolChanged,
                    buttonStyleData: ButtonStyleData(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      height: 36,
                      width: MediaQuery.of(context).size.width * 0.23,
                    ),
                    dropdownStyleData: DropdownStyleData(
                      maxHeight: 200,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: Colors.white,
                      ),
                      offset: const Offset(0, -3),
                    ),
                    iconStyleData: const IconStyleData(
                      icon: Icon(
                        Icons.keyboard_arrow_down,
                        size: 16,
                        color: Colors.black54,
                      ),
                      iconSize: 18,
                      iconEnabledColor: Colors.black54,
                      openMenuIcon: Icon(
                        Icons.keyboard_arrow_up,
                        size: 16,
                        color: Colors.black54,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            suffixIcon: isLoading
                ? Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Theme.of(context).brightness == Brightness.dark
                              ? Colors.white
                              : AppStyle.primaryColor,
                        ),
                      ),
                    ),
                  )
                : null,
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            color: Colors.transparent,
            child: Container(
              margin: const EdgeInsets.only(top: 5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (context, index) {
                  final option = options.elementAt(index);
                  return InkWell(
                    onTap: () {
                      onSelected(option);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Text(
                        option,
                        style: GoogleFonts.manrope(
                          fontSize: 14,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Dropdown to select from available Odoo databases after URL validation
class _DatabaseDropdown extends StatelessWidget {
  final List<String> databases;
  final String? selectedDatabase;
  final void Function(String?) onDatabaseChanged;

  const _DatabaseDropdown({
    required this.databases,
    required this.selectedDatabase,
    required this.onDatabaseChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (databases.isEmpty) return const SizedBox.shrink();
    final uniqueDatabases = databases.toSet().toList();

    return DropdownButtonFormField2<String>(
      value: uniqueDatabases.contains(selectedDatabase)
          ? selectedDatabase
          : null,
      isExpanded: true,
      hint: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          "Select Database",
          style: GoogleFonts.manrope(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: Colors.black.withOpacity(.4),
          ),
        ),
      ),
      items: uniqueDatabases
          .map(
            (db) => DropdownMenuItem(
              value: db,
              child: Text(
                db,
                style: GoogleFonts.manrope(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.black,
                ),
              ),
            ),
          )
          .toList(),
      onChanged: onDatabaseChanged,
      decoration: InputDecoration(
        prefixIcon: const Padding(
          padding: EdgeInsets.only(left: 8, right: 0),
          child: Icon(Icons.storage, size: 20, color: Colors.black54),
        ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 14,
          minHeight: 20,
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
      dropdownStyleData: DropdownStyleData(
        maxHeight: 200,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: Colors.white,
        ),
        offset: const Offset(0, -4),
      ),
      iconStyleData: const IconStyleData(
        icon: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.black54),
      ),
    );
  }
}
