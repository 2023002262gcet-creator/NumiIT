import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../l10n/app_localizations.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/providers/history_provider.dart';
import '../../core/providers/scan_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/utils/error_formatter.dart';
import '../../shared/utils/scan_image.dart';
import 'widgets/camera_controls.dart';
import 'widgets/mode_selector.dart';
import 'widgets/scan_mode_sheet.dart';
import 'widgets/two_sided_capture_dialog.dart';
import 'widgets/viewfinder_overlay.dart';

class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  bool _permissionDenied = false;
  bool _initializing = true;
  bool _initInFlight = false;
  String? _errorMessage;
  Timer? _watchdogTimer;
  bool _capturing = false;
  String _flashMode = 'off';
  CameraMode _mode = CameraMode.single;
  double _zoom = 1.0;
  double _baseZoom = 1.0;
  late AnimationController _scanLineController;
  String? _lastThumbPath;
  bool _showInstructions = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scanLineController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

    if (kIsWeb) {
      _initializing = false;
    } else {
      _initCamera();
    }
    _maybeShowInstructions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _watchdogTimer?.cancel();
    _scanLineController.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final CameraController? cameraController = _controller;

    if (cameraController == null || !cameraController.value.isInitialized) {
      if (state == AppLifecycleState.resumed && !_permissionDenied && !_initInFlight) {
        _initCamera();
      }
      return;
    }

    if (state == AppLifecycleState.inactive) {
      cameraController.dispose();
      _controller = null;
    } else if (state == AppLifecycleState.resumed) {
      _setupController(cameraController.description);
    }
  }

  Future<void> _maybeShowInstructions() async {
    final settings = ref.read(settingsProvider);
    if (!settings.cameraInstructionsSeen) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;
      setState(() {
        _showInstructions = true;
      });
      ref.read(settingsProvider.notifier).setCameraInstructionsSeen();
      Timer(const Duration(seconds: 4), () {
        if (mounted) {
          setState(() {
            _showInstructions = false;
          });
        }
      });
    }
  }

  Future<void> _initCamera() async {
    if (_initInFlight) return;
    _initInFlight = true;
    _watchdogTimer?.cancel();
    if (mounted) {
      setState(() {
        _initializing = true;
        _errorMessage = null;
        _permissionDenied = false;
      });
    }

    // Safety watchdog: ensure UI is never stuck on spinner forever
    _watchdogTimer = Timer(const Duration(seconds: 7), () {
      if (mounted && _initializing && (_controller == null || !_controller!.value.isInitialized)) {
        setState(() {
          _initializing = false;
          _errorMessage = 'Camera initialization timed out. You can retry or choose a coin photo from your gallery.';
        });
      }
    });

    try {
      if (!kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS)) {
        var status = await Permission.camera.status;
        if (!status.isGranted) {
          status = await Permission.camera.request();
        }
        if (!status.isGranted) {
          _watchdogTimer?.cancel();
          if (mounted) {
            setState(() {
              _permissionDenied = true;
              _initializing = false;
            });
          }
          return;
        }
      }

      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        _watchdogTimer?.cancel();
        if (mounted) {
          setState(() {
            _initializing = false;
            _errorMessage = 'No camera hardware detected on this device. You can pick an image from the gallery to scan.';
          });
        }
        return;
      }

      await _setupController(_cameras.first);
      _watchdogTimer?.cancel();

      final recent = await ref.read(historyProvider.notifier).getRecent(limit: 1);
      if (recent.isNotEmpty && mounted) {
        setState(() => _lastThumbPath = recent.first.imageThumbnailPath);
      }
    } catch (e) {
      _watchdogTimer?.cancel();
      if (kDebugMode) {
        debugPrint('Error initializing camera: $e');
      }
      if (mounted) {
        setState(() {
          _initializing = false;
          _errorMessage =
              'Could not open the camera right now. Please tap Retry or choose a coin photo from your gallery.';
        });
      }
    } finally {
      _initInFlight = false;
    }
  }

  Future<void> _setupController(CameraDescription camera) async {
    try {
      await _controller?.dispose();
    } catch (_) {}

    // Fallback order: High -> Medium -> Low
    const presets = [
      ResolutionPreset.high,
      ResolutionPreset.medium,
      ResolutionPreset.low,
    ];

    for (final preset in presets) {
      try {
        _controller = CameraController(
          camera,
          preset,
          enableAudio: false,
        );
        await _controller!.initialize();
        if (mounted) {
          setState(() {
            _initializing = false;
            _errorMessage = null;
          });
        }
        return;
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Camera preset $preset failed: $e');
        }
      }
    }

    if (mounted) {
      setState(() {
        _initializing = false;
        _errorMessage = 'Camera hardware could not be initialized with supported presets.';
      });
    }
  }

  Future<void> _flipCamera() async {
    if (_cameras.length < 2) return;
    final current = _controller?.description;
    final next = _cameras.firstWhere(
      (c) => c != current,
      orElse: () => _cameras.last,
    );
    setState(() => _initializing = true);
    await _setupController(next);
  }

  Future<void> _cycleFlash() async {
    final nextMode = switch (_flashMode) {
      'off' => 'on',
      'on' => 'auto',
      _ => 'off',
    };

    if (_controller != null && _controller!.value.isInitialized) {
      try {
        final mappedMode = switch (nextMode) {
          'on' => FlashMode.torch,
          'auto' => FlashMode.auto,
          _ => FlashMode.off,
        };
        await _controller!.setFlashMode(mappedMode);
        setState(() {
          _flashMode = nextMode;
        });
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Flash mode toggle failed: $e');
        }
        setState(() {
          _flashMode = nextMode;
        });
      }
    } else {
      setState(() {
        _flashMode = nextMode;
      });
    }
  }

  Future<void> _capture() async {
    if (_controller == null || !_controller!.value.isInitialized) return;
    setState(() => _capturing = true);
    try {
      final file = await _controller!.takePicture();
      final imageService = ref.read(imageServiceProvider);
      final saved = await imageService.saveCapturedImage(file.path);
      if (await imageService.isBlurry(saved)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Image is blurry, try again'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        setState(() => _capturing = false);
        return;
      }
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      await _navigateWithModeSelection(saved);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppErrorFormatter.snackBarMessage(e, isAdmin: false, action: 'capture photo'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  Future<void> _gallery() async {
    final paths = await ref.read(imageServiceProvider).pickMultipleFromGallery();
    if (paths.isEmpty || !mounted) return;
    if (paths.length == 1) {
      await _navigateWithModeSelection(paths.first);
    } else {
      // For batch: show mode sheet once, apply to all
      final mode = await ScanModeSheet.show(context);
      if (mode == null || !mounted) return;
      context.push(
        '/detection',
        extra: {'paths': paths, 'mode': mode.name},
      );
    }
  }

  /// Shows scan mode selection sheet, then navigates to detection.
  Future<void> _navigateWithModeSelection(String imagePath) async {
    final mode = await ScanModeSheet.show(context);
    if (mode == null || !mounted) return;
    if (mode == ScanMode.paired) {
      await TwoSidedCaptureDialog.show(context, initialObversePath: imagePath);
      return;
    }
    context.push(
      '/detection',
      extra: {'path': imagePath, 'mode': mode.name},
    );
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return _buildWebGalleryScreen(context);
    }

    if (_permissionDenied) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
          ),
          title: const Text('Camera Permission'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.no_photography, size: 64, color: Colors.white54),
                const SizedBox(height: 16),
                Text(
                  'Camera permission required',
                  style: AppTypography.body(16, color: Colors.white, weight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Text(
                  'NumiIT needs camera access to scan coins. Please grant access in Settings, or import a photo from your gallery.',
                  textAlign: TextAlign.center,
                  style: AppTypography.body(13, color: Colors.white70),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: openAppSettings,
                  icon: const Icon(Icons.settings),
                  label: const Text('Open Settings'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: AppColors.primaryDark,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _gallery,
                  icon: const Icon(Icons.photo_library, color: Colors.white),
                  label: const Text('Pick from Gallery', style: TextStyle(color: Colors.white)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.white30),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_errorMessage != null || (_cameras.isEmpty && !_initializing)) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
          ),
          title: const Text('Camera'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.videocam_off_outlined, size: 64, color: Colors.amber),
                const SizedBox(height: 16),
                Text(
                  'Camera Unavailable',
                  style: AppTypography.body(16, color: Colors.white, weight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Text(
                  _errorMessage ?? 'Unable to connect to camera on this device.',
                  textAlign: TextAlign.center,
                  style: AppTypography.body(13, color: Colors.white70),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: _initCamera,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry Camera'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: AppColors.primaryDark,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _gallery,
                  icon: const Icon(Icons.photo_library, color: Colors.white),
                  label: const Text('Pick from Gallery', style: TextStyle(color: Colors.white)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.white30),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_initializing || _controller == null || !_controller!.value.isInitialized) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: AppColors.accent),
              const SizedBox(height: 16),
              const Text('Starting camera...', style: TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 20),
              TextButton.icon(
                onPressed: _gallery,
                icon: const Icon(Icons.photo_library, color: Colors.white60, size: 18),
                label: const Text('Pick from Gallery instead', style: TextStyle(color: Colors.white60, fontSize: 13)),
              ),
            ],
          ),
        ),
      );
    }

    final settings = ref.watch(settingsProvider);

    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: _circleBtn(Icons.arrow_back, () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/home');
          }
        }),
        title: Text(
          AppLocalizations.of(context)?.scanACoin ?? 'Scan Coin',
          style: AppTypography.body(16, color: Colors.white, weight: FontWeight.w600),
        ),
        centerTitle: true,
        actions: [
          _circleBtn(Icons.flip_camera_android, _flipCamera),
          const SizedBox(width: 8),
          _circleBtn(
            switch (_flashMode) {
              'on' => Icons.flash_on,
              'auto' => Icons.flash_auto,
              _ => Icons.flash_off,
            },
            _cycleFlash,
            color: _flashMode != 'off' ? AppColors.accent : Colors.white,
          ),
          const SizedBox(width: 8),
          _circleBtn(
            settings.gridOverlay ? Icons.grid_on : Icons.grid_off,
            () {
              ref.read(settingsProvider.notifier).setGridOverlay(
                    !settings.gridOverlay,
                  );
            },
            color: settings.gridOverlay ? AppColors.accent : Colors.white,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTapDown: (d) {
              final point = d.localPosition;
              try {
                _controller?.setFocusPoint(
                  Offset(
                    (point.dx / MediaQuery.sizeOf(context).width).clamp(0.0, 1.0),
                    (point.dy / MediaQuery.sizeOf(context).height).clamp(0.0, 1.0),
                  ),
                );
              } catch (_) {}
            },
            onScaleStart: (_) => _baseZoom = _zoom,
            onScaleUpdate: (d) async {
              final ctrl = _controller;
              if (ctrl == null || !ctrl.value.isInitialized) return;
              try {
                final minZoom = await ctrl.getMinZoomLevel();
                final maxZoom = await ctrl.getMaxZoomLevel();
                final nextZoom = (_baseZoom * d.scale).clamp(minZoom, maxZoom);
                if (!mounted) return;
                setState(() => _zoom = nextZoom);
                await ctrl.setZoomLevel(nextZoom);
              } catch (_) {}
            },
            child: CameraPreview(_controller!),
          ),
          AnimatedBuilder(
            animation: _scanLineController,
            builder: (_, __) => ViewfinderOverlay(
              showGrid: settings.gridOverlay,
              scanLineProgress: _scanLineController.value,
            ),
          ),
          SafeArea(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const Spacer(),
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Position coin within frame',
                    style: TextStyle(color: Colors.white60, fontSize: 13),
                  ),
                ),
                ModeSelector(
                  selected: _mode,
                  onChanged: (m) => setState(() => _mode = m),
                ),
                CameraControls(
                  isCapturing: _capturing,
                  onCapture: _capture,
                  onFlip: _flipCamera,
                  onGallery: _gallery,
                  onThumbnailTap: () => context.go('/history'),
                  lastThumbnail: _lastThumbPath != null
                      ? ScanImage(
                          path: _lastThumbPath!,
                          width: 48,
                          height: 48,
                          borderRadius: BorderRadius.circular(24),
                        )
                      : null,
                ),
              ],
            ),
          ),
          if (_showInstructions)
            Positioned(
              top: kIsWeb ? 80 : 100,
              left: 16,
              right: 16,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 300),
                builder: (context, value, child) {
                  return Opacity(
                    opacity: value,
                    child: child,
                  );
                },
                child: Card(
                  color: Colors.black.withValues(alpha: 0.8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: AppColors.accent, width: 1.5),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, color: AppColors.accent, size: 20),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Hold steady · Good lighting · Fill the frame',
                            style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white60, size: 18),
                          onPressed: () {
                            setState(() {
                              _showInstructions = false;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildWebGalleryScreen(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryDark,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: const Text('Import Coin Image'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.web, size: 64, color: Colors.white54),
              const SizedBox(height: 16),
              Text(
                'Camera is not available in the browser.\nUse gallery import to scan a coin.',
                textAlign: TextAlign.center,
                style: AppTypography.body(14, color: Colors.white70),
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: _gallery,
                icon: const Icon(Icons.photo_library),
                label: const Text('Pick from Gallery'),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
                child: const Text('Go Back', style: TextStyle(color: Colors.white54)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _circleBtn(IconData icon, VoidCallback onTap, {Color? color}) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.15),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color ?? Colors.white, size: 22),
      ),
    );
  }
}
