import 'dart:io';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wa_status_saver_new/main.dart';

class ViewPhotos extends StatefulWidget {
  final String imgPath;
  const ViewPhotos({
    Key? key,
    required this.imgPath,
  }) : super(key: key);

  @override
  _ViewPhotosState createState() => _ViewPhotosState();
}

class _ViewPhotosState extends State<ViewPhotos> {
  bool _isLoading = false;

  Future<void> _saveFile() async {
    setState(() => _isLoading = true);
    try {
      final file = File(widget.imgPath);
      final isVideo = widget.imgPath.toLowerCase().endsWith('.mp4') ||
          widget.imgPath.toLowerCase().endsWith('.mkv') ||
          widget.imgPath.toLowerCase().endsWith('.3gp');

      if (isVideo) {
        await Gal.putVideo(widget.imgPath);
      } else {
        final bytes = await file.readAsBytes();
        await Gal.putImageBytes(bytes);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Saved successfully to Gallery!'),
            backgroundColor: waGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _shareFile() {
    Share.shareXFiles([XFile(widget.imgPath)], text: 'Check out this status!');
  }

  Future<void> _deleteFile() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Status'),
        content: const Text('Are you sure you want to delete this file?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final file = File(widget.imgPath);
        if (await file.exists()) {
          await file.delete();
          if (mounted) {
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Deleted successfully')),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVideo = widget.imgPath.toLowerCase().endsWith('.mp4') ||
        widget.imgPath.toLowerCase().endsWith('.mkv') ||
        widget.imgPath.toLowerCase().endsWith('.3gp');

    return Scaffold(
      backgroundColor: const Color(0xFF1E1E1E), // Dark modern background
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Stack(
        children: [
          // Main Content
          Column(
            children: [
              // Image area takes up most of the screen
              Expanded(
                child: Center(
                  child: isVideo
                      ? const Icon(Icons.videocam, color: Colors.white, size: 100)
                      : Image.file(
                          File(widget.imgPath),
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) => const Text(
                            'Image not found',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                ),
              ),
              
              // --- THE NEW FLOATING ACTION PILL ---
              Padding(
                padding: const EdgeInsets.only(left: 16, right: 16, bottom: 24),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2C2C2C), // Dark grey pill
                    borderRadius: BorderRadius.circular(30), // Fully rounded edges
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildActionButton(Icons.download_rounded, 'Save', _saveFile),
                      _buildActionButton(Icons.share_rounded, 'Share', _shareFile),
                      _buildActionButton(Icons.reply_rounded, 'Repost', () {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Repost coming soon!')));
                      }),
                      _buildActionButton(Icons.wallpaper_rounded, 'Set As', () {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Set As coming soon!')));
                      }),
                      _buildActionButton(Icons.delete_outline_rounded, 'Delete', _deleteFile, isRed: true),
                    ],
                  ),
                ),
              ),
            ],
          ),
          
          // Loading Overlay
          if (_isLoading)
            Container(
              color: Colors.black54,
              child: const Center(
                child: CircularProgressIndicator(color: waGreen),
              ),
            ),
        ],
      ),
    );
  }

  // Helper widget for the buttons inside the pill
  Widget _buildActionButton(IconData icon, String label, VoidCallback onTap, {bool isRed = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon, 
            color: isRed ? Colors.redAccent : Colors.white, 
            size: 26,
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              color: isRed ? Colors.redAccent : Colors.grey[300],
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}