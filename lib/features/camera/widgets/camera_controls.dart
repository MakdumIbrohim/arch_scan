import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import '../viewmodel/camera_scan_viewmodel.dart';

class CameraTopBar extends StatelessWidget {
  final CameraScanViewModel viewModel;
  final Color accentColor;
  final VoidCallback onClose;
  final VoidCallback onCycleFlash;
  final VoidCallback onToggleEnhance;
  final VoidCallback onCycleResolution;
  final VoidCallback onOpenSettings;

  const CameraTopBar({
    super.key,
    required this.viewModel,
    required this.accentColor,
    required this.onClose,
    required this.onCycleFlash,
    required this.onToggleEnhance,
    required this.onCycleResolution,
    required this.onOpenSettings,
  });

  IconData _getFlashIcon() {
    switch (viewModel.flashMode) {
      case FlashMode.torch:
        return Icons.flash_on;
      case FlashMode.auto:
        return Icons.flash_auto;
      case FlashMode.always:
        return Icons.flashlight_on;
      default:
        return Icons.flash_off;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.75),
                Colors.transparent,
              ],
            ),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 26),
                    onPressed: onClose,
                    tooltip: 'Tutup',
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        constraints:
                            const BoxConstraints(minWidth: 38, minHeight: 38),
                        padding: EdgeInsets.zero,
                        icon: Icon(
                          _getFlashIcon(),
                          color: viewModel.flashMode == FlashMode.off
                              ? Colors.white
                              : Colors.amber,
                          size: 22,
                        ),
                        tooltip: 'Lampu Kilat',
                        onPressed: onCycleFlash,
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        constraints:
                            const BoxConstraints(minWidth: 38, minHeight: 38),
                        padding: EdgeInsets.zero,
                        icon: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: viewModel.autoEnhance
                                  ? accentColor
                                  : Colors.white60,
                              width: 1.5,
                            ),
                          ),
                          child: Icon(
                            Icons.auto_fix_high,
                            color: viewModel.autoEnhance
                                ? accentColor
                                : Colors.white,
                            size: 15,
                          ),
                        ),
                        tooltip: 'Penyempurnaan Otomatis',
                        onPressed: onToggleEnhance,
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: onCycleResolution,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            border:
                                Border.all(color: Colors.white70, width: 1.2),
                          ),
                          child: const Text(
                            'HD',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        constraints:
                            const BoxConstraints(minWidth: 38, minHeight: 38),
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.more_vert,
                            color: Colors.white, size: 22),
                        tooltip: 'Pengaturan Lanjutan',
                        onPressed: onOpenSettings,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CameraBottomDock extends StatelessWidget {
  final CameraScanViewModel viewModel;
  final Color accentColor;
  final ValueChanged<String> onSelectMode;
  final VoidCallback onShowFeatures;
  final VoidCallback onCapture;
  final VoidCallback onPickGallery;
  final VoidCallback onFinishBatch;

  const CameraBottomDock({
    super.key,
    required this.viewModel,
    required this.accentColor,
    required this.onSelectMode,
    required this.onShowFeatures,
    required this.onCapture,
    required this.onPickGallery,
    required this.onFinishBatch,
  });

  @override
  Widget build(BuildContext context) {
    final modes = [
      (label: 'Kode QR', mode: 'Kode QR', badge: true),
      (label: 'Tanda tangan', mode: 'Tanda tangani', badge: true),
      (label: 'Scan', mode: 'Scan', badge: false),
      (label: 'Buku', mode: 'Buku', badge: false),
      (label: 'Hapus Cerdas', mode: 'Hapus Cerdas', badge: false),
      (label: 'Kartu ID', mode: 'Kartu ID', badge: false),
    ];

    return Stack(
      children: [
        if (viewModel.activeMode != 'Kode QR')
          Positioned(
            bottom: 160,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xCC18181B),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white12, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _PillOption(
                      label: 'Satu',
                      isSelected: !viewModel.isBatchMode,
                      onTap: () => viewModel.setBatchMode(false),
                    ),
                    const SizedBox(width: 2),
                    _PillOption(
                      label: 'Batch',
                      isSelected: viewModel.isBatchMode,
                      onTap: () => viewModel.setBatchMode(true),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Positioned(
          bottom: 110,
          left: 0,
          right: 0,
          child: Center(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: modes
                    .map((m) => Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: _ModeCarouselItem(
                            label: m.label,
                            hasBadge: m.badge,
                            isSelected: viewModel.activeMode == m.mode,
                            accentColor: accentColor,
                            onTap: () => onSelectMode(m.mode),
                          ),
                        ))
                    .toList(),
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            top: false,
            child: Container(
              height: 96,
              padding: const EdgeInsets.symmetric(horizontal: 32),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Colors.black87, Colors.transparent],
                ),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SizedBox(
                        width: 68,
                        child: GestureDetector(
                          onTap: onShowFeatures,
                          behavior: HitTestBehavior.opaque,
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.apps, color: Colors.white, size: 26),
                              SizedBox(height: 4),
                              Text(
                                'Fitur',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: viewModel.isTakingPicture ? null : onCapture,
                        child: Container(
                          width: 74,
                          height: 74,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: accentColor, width: 3.5),
                          ),
                          padding: const EdgeInsets.all(4),
                          child: Container(
                            decoration: BoxDecoration(
                              color: viewModel.isTakingPicture
                                  ? Colors.grey
                                  : Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: viewModel.isTakingPicture
                                ? const Center(
                                    child: SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.black),
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 68,
                        child: viewModel.isBatchMode &&
                                viewModel.batchQueue.isNotEmpty
                            ? GestureDetector(
                                onTap: onFinishBatch,
                                child: Container(
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: accentColor,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: Colors.white, width: 1.5),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        '${viewModel.batchQueue.length}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                      const Text(
                                        'Selesai',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : GestureDetector(
                                onTap: onPickGallery,
                                behavior: HitTestBehavior.opaque,
                                child: const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.photo_library_outlined,
                                        color: Colors.white, size: 26),
                                    SizedBox(height: 4),
                                    Text(
                                      'Impor',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PillOption extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _PillOption({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 64,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF3F3F46) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.white60,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}

class _ModeCarouselItem extends StatelessWidget {
  final String label;
  final bool hasBadge;
  final bool isSelected;
  final Color accentColor;
  final VoidCallback onTap;

  const _ModeCarouselItem({
    required this.label,
    required this.hasBadge,
    required this.isSelected,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? accentColor : Colors.white70,
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  letterSpacing: 0.3,
                ),
              ),
              if (hasBadge) ...[
                const SizedBox(width: 2),
                Container(
                  width: 5,
                  height: 5,
                  decoration: const BoxDecoration(
                    color: Color(0xFFEF4444),
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Container(
            width: isSelected ? 16 : 0,
            height: 2.5,
            decoration: BoxDecoration(
              color: isSelected ? accentColor : Colors.transparent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }
}
