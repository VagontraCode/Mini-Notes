import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:notes/colors.dart'; // Your AppColors
import 'package:notes/components/folders.dart';
import 'package:notes/components/notes.dart';
import 'package:notes/helper/db.dart';
import 'package:share_plus/share_plus.dart';
import 'package:record/record.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:notes/helper/notification_service.dart';

class Noteedit extends StatefulWidget {
  final Notes? note;
  const Noteedit({super.key, this.note});

  @override
  State<Noteedit> createState() => _NoteeditState();
}

class _NoteeditState extends State<Noteedit> {
  late final QuillController _quillController;
  final TextEditingController _titleController = TextEditingController();
  final LocalDatabaseService _dbService = LocalDatabaseService();

  // Audio & Speech Controllers
  late AudioRecorder _audioRecorder;
  late AudioPlayer _audioPlayer;
  late stt.SpeechToText _speech;

  // State
  Color _selectedColor = Colors.white;
  List<Folders> _folders = [];
  Folders? _selectedFolder;
  bool _isLoading = true;

  // Recording State
  bool _isRecording = false;
  String? _audioPath;
  String? _imagePath;
  DateTime? _reminderDate;
  bool _isLocked = false;
  bool _isPlaying = false;
  bool _isListening = false;

  final LocalAuthentication _auth = LocalAuthentication();

  @override
  void initState() {
    super.initState();
    _quillController = QuillController.basic();
    _audioRecorder = AudioRecorder();
    _audioPlayer = AudioPlayer();
    _speech = stt.SpeechToText();
    _loadInitialData();

    _audioPlayer.playerStateStream.listen((state) {
      if (mounted) {
        setState(() {
          _isPlaying = state.playing;
          if (state.processingState == ProcessingState.completed) {
            _isPlaying = false;
          }
        });
      }
    });
  }

  // --- DATA HANDLING LOGIC (All your original logic is preserved) ---

  Future<void> _loadInitialData() async {
    await _loadFolders();
    _initializeNoteData();
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadFolders() async {
    try {
      final loadedFolders = await _dbService.getFolders();
      if (mounted) {
        _folders = loadedFolders;
        // Ensure a default folder is selected if none is set
        if (_folders.isNotEmpty && _selectedFolder == null) {
          _selectedFolder = _folders.first;
        }
      }
    } catch (e) {
      _showErrorSnackBar('Failed to load folders');
    }
  }

  void _initializeNoteData() {
    if (widget.note != null) {
      _titleController.text = widget.note!.title;
      _selectedColor = widget.note!.color;
      _audioPath = widget.note!.audioPath;
      _imagePath = widget.note!.imagePath;
      _isLocked = widget.note!.isLocked;
      _reminderDate = widget.note!.reminderDate;

      try {
        final descriptionJson = jsonDecode(widget.note!.description);
        _quillController.document = Document.fromJson(descriptionJson);
      } catch (e) {
        _quillController.document = Document()
          ..insert(0, widget.note!.description);
      }

      if (widget.note!.folderId != null) {
        _selectedFolder = _folders.firstWhere(
          (f) => f.id == widget.note!.folderId,
          orElse: () => _folders.isNotEmpty ? _folders.first : _folders.first,
        );
      }
    } else if (_folders.isNotEmpty) {
      // Default to the first folder for new notes
      _selectedFolder = _folders.first;
    }
  }

  Future<bool> _saveNote() async {
    // Don't save if both title and description are empty
    if (_titleController.text.isEmpty &&
        _quillController.document.isEmpty() &&
        _audioPath == null &&
        _imagePath == null) {
      return true;
    }

    try {
      final note = Notes(
        id: widget.note?.id,
        title: _titleController.text.trim(),
        description: jsonEncode(_quillController.document.toDelta().toJson()),
        color: _selectedColor,
        folderId: _selectedFolder?.id,
        createdAt: widget.note?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
        audioPath: _audioPath,
        imagePath: _imagePath,
        isLocked: _isLocked,
        reminderDate: _reminderDate,
      );

      int noteId;
      if (widget.note == null) {
        noteId = await _dbService.addNote(note);
      } else {
        await _dbService.updateNote(note);
        noteId = widget.note!.id!;
      }

      // Schedule notification if reminder set
      if (_reminderDate != null && _reminderDate!.isAfter(DateTime.now())) {
        await NotificationService().scheduleNotification(
          id: noteId,
          title: 'Note Reminder: ${_titleController.text}',
          body: _quillController.document.toPlainText().substring(
            0,
            _quillController.document.toPlainText().length > 50
                ? 50
                : _quillController.document.toPlainText().length,
          ),
          scheduledDate: _reminderDate!,
        );
      }
      return true;
    } catch (e) {
      _showErrorSnackBar('Failed to save note');
      return false;
    }
  }

  // --- AUDIO & SPEECH METHODS ---

  Future<void> _startRecording() async {
    try {
      if (await _audioRecorder.hasPermission()) {
        final directory = await getApplicationDocumentsDirectory();
        final path =
            '${directory.path}/recording_${DateTime.now().millisecondsSinceEpoch}.m4a';

        const config = RecordConfig();
        await _audioRecorder.start(config, path: path);

        setState(() {
          _isRecording = true;
          _audioPath = path;
        });
      }
    } catch (e) {
      _showErrorSnackBar('Error starting recording: $e');
    }
  }

  Future<void> _stopRecording() async {
    try {
      final path = await _audioRecorder.stop();
      setState(() {
        _isRecording = false;
        _audioPath = path;
      });
    } catch (e) {
      _showErrorSnackBar('Error stopping recording: $e');
    }
  }

  Future<void> _playRecording() async {
    try {
      if (_audioPath != null && File(_audioPath!).existsSync()) {
        await _audioPlayer.setFilePath(_audioPath!);
        _audioPlayer.play();
      }
    } catch (e) {
      _showErrorSnackBar('Error playing recording: $e');
    }
  }

  Future<void> _stopPlayback() async {
    await _audioPlayer.stop();
  }

  Future<void> _toggleListen() async {
    if (!_isListening) {
      bool available = await _speech.initialize();
      if (available) {
        setState(() => _isListening = true);
        _speech.listen(
          onResult: (val) {
            if (val.finalResult) {
              setState(() => _isListening = false);
              final index = _quillController.selection.baseOffset;
              _quillController.document.insert(
                index,
                ' ${val.recognizedWords}',
              );
            }
          },
        );
      }
    } else {
      setState(() => _isListening = false);
      _speech.stop();
    }
  }

  Future<void> _pickImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);

    if (image != null) {
      setState(() => _imagePath = image.path);
    }
  }

  Future<void> _toggleLock() async {
    try {
      final bool canAuthenticateWithBiometrics = await _auth.canCheckBiometrics;
      final bool canAuthenticate =
          canAuthenticateWithBiometrics || await _auth.isDeviceSupported();

      if (canAuthenticate) {
        final bool didAuthenticate = await _auth.authenticate(
          localizedReason: 'Please authenticate to lock/unlock this note',
          // options: const AuthenticationOptions(stickyAuth: true),
        );
        if (didAuthenticate) {
          setState(() => _isLocked = !_isLocked);
        }
      }
    } catch (e) {
      _showErrorSnackBar('Authentication error: $e');
    }
  }

  Future<void> _pickReminderDate() async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: _reminderDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2101),
    );

    if (pickedDate != null) {
      final TimeOfDay? pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_reminderDate ?? DateTime.now()),
      );

      if (pickedTime != null) {
        setState(() {
          _reminderDate = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          );
        });
      }
    }
  }

  Future<void> _exportToPdf() async {
    final pdf = pw.Document();
    final title = _titleController.text;
    final content = _quillController.document.toPlainText();

    pdf.addPage(
      pw.Page(
        build: (pw.Context context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              title,
              style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 20),
            pw.Text(content),
          ],
        ),
      ),
    );

    await Printing.sharePdf(bytes: await pdf.save(), filename: '$title.pdf');
  }

  Future<void> _shareNote() async {
    try {
      final title = _titleController.text;
      final content = _quillController.document.toPlainText();
      await Share.share('$title\n\n$content', subject: title);
    } catch (e) {
      _showErrorSnackBar('Failed to share note');
    }
  }

  void _showErrorSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  void dispose() {
    _quillController.dispose();
    _titleController.dispose();
    _audioRecorder.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  // --- UI HELPER METHODS (New modern UI components) ---

  void _showColorPickerBottomSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Note Color', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 20),
            Wrap(
              spacing: 15,
              runSpacing: 15,
              children: AppColors.noteColors.map((color) {
                return GestureDetector(
                  onTap: () {
                    setState(() => _selectedColor = color);
                    Navigator.pop(context);
                  },
                  child: Container(
                    width: 45,
                    height: 45,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color,
                      border: Border.all(color: Colors.black.withOpacity(0.1)),
                    ),
                    child: _selectedColor == color
                        ? const Icon(Icons.check, color: Colors.black)
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _showFolderPickerBottomSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Text(
              'Select Folder',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _folders.length,
              itemBuilder: (context, index) {
                final folder = _folders[index];
                return ListTile(
                  leading: Icon(
                    Icons.folder_outlined,
                    color: _selectedFolder?.id == folder.id
                        ? Theme.of(context).primaryColor
                        : Colors.grey,
                  ),
                  title: Text(folder.name),
                  onTap: () {
                    setState(() => _selectedFolder = folder);
                    Navigator.pop(context);
                  },
                  trailing: _selectedFolder?.id == folder.id
                      ? const Icon(Icons.check, color: Colors.blue)
                      : null,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // --- BUILD METHOD (Completely redesigned UI) ---

  @override
  Widget build(BuildContext context) {
    // A PopScope handles the automatic saving when the user navigates back.
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) async {
        if (didPop) return;
        final shouldPop = await _saveNote();
        if (shouldPop && mounted) {
          Navigator.pop(context);
        }
      },
      child: Hero(
        tag: 'note_${widget.note?.id ?? 'new'}',
        child: Scaffold(
          backgroundColor: _selectedColor,
          appBar: AppBar(
            backgroundColor: Colors.transparent, // Make it blend with the body
            elevation: 0,
            iconTheme: const IconThemeData(color: Colors.black),
            actions: [
              // Dictation Button
              IconButton(
                icon: Icon(_isListening ? Icons.mic : Icons.mic_none),
                color: _isListening ? Colors.red : Colors.black,
                onPressed: _toggleListen,
                tooltip: 'Dictate',
              ),
              // Recording Button
              IconButton(
                icon: Icon(
                  _isRecording ? Icons.stop_circle : Icons.fiber_manual_record,
                ),
                color: _isRecording ? Colors.red : Colors.black,
                onPressed: _isRecording ? _stopRecording : _startRecording,
                tooltip: _isRecording ? 'Stop Recording' : 'Record Voice Memo',
              ),
              // Image Button
              IconButton(
                icon: const Icon(Icons.image_outlined),
                onPressed: _pickImage,
                tooltip: 'Attach Image',
              ),
              // Lock Button
              IconButton(
                icon: Icon(_isLocked ? Icons.lock : Icons.lock_open_outlined),
                onPressed: _toggleLock,
                tooltip: _isLocked ? 'Unlock Note' : 'Lock Note',
              ),
              // "More" menu for a cleaner look
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'color') _showColorPickerBottomSheet();
                  if (value == 'folder') _showFolderPickerBottomSheet();
                  if (value == 'share') _shareNote();
                  if (value == 'pdf') _exportToPdf();
                  if (value == 'reminder') _pickReminderDate();
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'color',
                    child: ListTile(
                      leading: Icon(Icons.color_lens_outlined),
                      title: Text('Change Color'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'folder',
                    child: ListTile(
                      leading: Icon(Icons.folder_open_outlined),
                      title: Text('Select Folder'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'reminder',
                    child: ListTile(
                      leading: Icon(Icons.alarm_add_outlined),
                      title: Text('Set Reminder'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'pdf',
                    child: ListTile(
                      leading: Icon(Icons.picture_as_pdf_outlined),
                      title: Text('Export as PDF'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'share',
                    child: ListTile(
                      leading: Icon(Icons.share_outlined),
                      title: Text('Share Note'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    // --- Main Content Area ---
                    Expanded(
                      child: SingleChildScrollView(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Title Field
                              TextField(
                                controller: _titleController,
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  hintText: 'Title',
                                  hintStyle: TextStyle(color: Colors.black38),
                                ),
                                style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: null, // Allow multiline titles
                              ),
                              const SizedBox(height: 10),

                              // Folder & Reminder Chip
                              Wrap(
                                spacing: 8,
                                children: [
                                  if (_selectedFolder != null)
                                    ActionChip(
                                      avatar: const Icon(
                                        Icons.folder_outlined,
                                        size: 16,
                                      ),
                                      label: Text(_selectedFolder!.name),
                                      onPressed: _showFolderPickerBottomSheet,
                                      backgroundColor: Colors.black.withOpacity(
                                        0.05,
                                      ),
                                    ),
                                  if (_reminderDate != null)
                                    InputChip(
                                      avatar: const Icon(
                                        Icons.alarm_rounded,
                                        size: 16,
                                      ),
                                      label: Text(
                                        'Reminder: ${_reminderDate!.day}/${_reminderDate!.month} ${_reminderDate!.hour}:${_reminderDate!.minute}',
                                      ),
                                      onPressed: _pickReminderDate,
                                      onDeleted: () =>
                                          setState(() => _reminderDate = null),
                                      backgroundColor: Colors.black.withOpacity(
                                        0.05,
                                      ),
                                    ),
                                ],
                              ),

                              // Image Display
                              if (_imagePath != null)
                                Stack(
                                  children: [
                                    Container(
                                      margin: const EdgeInsets.only(top: 10),
                                      width: double.infinity,
                                      height: 200,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(15),
                                        image: DecorationImage(
                                          image: FileImage(File(_imagePath!)),
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      top: 15,
                                      right: 5,
                                      child: CircleAvatar(
                                        backgroundColor: Colors.black54,
                                        child: IconButton(
                                          icon: const Icon(
                                            Icons.close,
                                            color: Colors.white,
                                          ),
                                          onPressed: () =>
                                              setState(() => _imagePath = null),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                              // Audio Player Widget
                              if (_audioPath != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withOpacity(0.05),
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                    child: Row(
                                      children: [
                                        IconButton(
                                          icon: Icon(
                                            _isPlaying
                                                ? Icons.stop
                                                : Icons.play_arrow,
                                          ),
                                          onPressed: _isPlaying
                                              ? _stopPlayback
                                              : _playRecording,
                                        ),
                                        const Expanded(
                                          child: Text('Voice Memo'),
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            size: 20,
                                          ),
                                          onPressed: () {
                                            setState(() => _audioPath = null);
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                ),

                              // Rich Text Editor
                              QuillEditor.basic(
                                config: const QuillEditorConfig(
                                  autoFocus:
                                      true, // Don't autofocus to allow title editing first
                                  expands:
                                      false, // Important for SingleChildScrollView
                                  padding: EdgeInsets.only(top: 16),
                                  scrollable: false, // Let the parent scroll
                                ),
                                controller: _quillController,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // --- Bottom Toolbar ---
                    Container(
                      decoration: BoxDecoration(
                        color: _selectedColor,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            spreadRadius: 1,
                            blurRadius: 5,
                            offset: const Offset(0, -3),
                          ),
                        ],
                      ),
                      child: SafeArea(
                        top: false, // Only apply safe area to the bottom
                        child: QuillSimpleToolbar(
                          config: QuillSimpleToolbarConfig(
                            toolbarSize: 24,
                            toolbarIconCrossAlignment: WrapCrossAlignment.start,
                            showAlignmentButtons: true,
                            showSubscript: false,
                            showSuperscript: false,
                            toolbarIconAlignment: WrapAlignment.center,
                            toolbarSectionSpacing: 4,
                            showSearchButton: false,
                            showQuote: false,
                            showCodeBlock: false,
                            showFontSize: true,
                            showIndent: false,
                            showColorButton: false,
                            showBackgroundColorButton: false,
                            showCenterAlignment: false,
                            showJustifyAlignment: false,
                            showLeftAlignment: false,
                            showRightAlignment: false,
                            showListBullets: false,
                            showListNumbers: false,
                            showListCheck: true, // Enable checklists
                            showRedo: true,
                            showUndo: true,
                            showHeaderStyle: false,
                            showInlineCode: false,
                          ),
                          controller: _quillController,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
