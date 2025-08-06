import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:google_ml_kit/google_ml_kit.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(AttendanceApp());
}

class AttendanceApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Registro de Asistencia',
      home: HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  @override
  _HomePageState createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;

  final List<Widget> _children = [
    StudentList(),
    AddStudent(),
    AddAttendanceRecord(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Registro de Asistencia Facial'),
      ),
      body: _children[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        items: [
          BottomNavigationBarItem(
            icon: Icon(Icons.list),
            label: 'Alumnos',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.add),
            label: 'Agregar Alumno',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.account_balance_wallet_sharp),
            label: 'Registro de Asistencia'
          ),
        ],
      ),
    );
  }
}

class StudentList extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('Alumnos').snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Center(child: CircularProgressIndicator());
        }

        final students = snapshot.data!.docs;

        return ListView.builder(
          itemCount: students.length,
          itemBuilder: (context, index) {
            final student = students[index];
            return ListTile(
              title: Text(student['nombre']),
              subtitle: Text('Matrícula: ${student['matricula']}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(Icons.edit),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => EditStudentDialog(student),
                      );
                    },
                  ),
                  IconButton(
                    icon: Icon(Icons.delete),
                    onPressed: () {
                      FirebaseFirestore.instance
                          .collection('Alumnos')
                          .doc(student.id)
                          .delete();
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
class AddAttendanceRecord extends StatefulWidget {
  @override
  _AddAttendanceRecordState createState() => _AddAttendanceRecordState();
}

class _AddAttendanceRecordState extends State<AddAttendanceRecord> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _teacherController = TextEditingController();
  DateTime? _selectedDate;
  File? _image;
  final ImagePicker _picker = ImagePicker();

  Future<void> _takePicture() async {
    final pickedFile = await _picker.pickImage(source: ImageSource.camera);
    if (pickedFile != null) {
      _image = File(pickedFile.path);
      setState(() {});
      await _detectFaces(_image!);
    }
  }

  Future<void> _detectFaces(File image) async {
    final inputImage = InputImage.fromFile(image);
    final faceDetector = GoogleMlKit.vision.faceDetector();
    final List<Face> faces = await faceDetector.processImage(inputImage);

    if (faces.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Rostro detectado')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se detectó ningún rostro, intenta nuevamente')),
      );
    }
    faceDetector.close();
  }

  Future<void> _saveAttendanceRecord() async {
    try {
      FirebaseFirestore firestore = FirebaseFirestore.instance;
      await firestore.collection('Registro').add({
        'materia': _subjectController.text,
        'maestro': _teacherController.text,
        'fecha': _selectedDate?.toIso8601String() ?? '',
        'imagen': _image?.path ?? '', // Ruta de la imagen capturada
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Registro guardado con éxito')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al guardar el registro: $e')),
      );
    }
  }

  Future<void> _pickDate() async {
    DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (pickedDate != null) {
      setState(() {
        _selectedDate = pickedDate;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true, // Permite que el formulario se ajuste al teclado
      appBar: AppBar(
        title: Text(''),
      ),
      body: SingleChildScrollView(  // Hace que el contenido sea desplazable
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  icon: Icon(Icons.camera_alt),
                  label: Text('Registrar Rasgo Facial'),
                  onPressed: _takePicture,
                ),
                if (_image != null)
                  Image.file(
                    _image!,
                    height: 150, // Ajusta el tamaño de la imagen
                    width: 150,  // Ajusta el tamaño de la imagen
                    fit: BoxFit.cover, // Ajusta el recorte si la imagen es más grande
                  ),
                TextFormField(
                  controller: _subjectController,
                  decoration: InputDecoration(labelText: 'Nombre de la Materia'),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Por favor ingresa el nombre de la materia';
                    }
                    return null;
                  },
                ),
                TextFormField(
                  controller: _teacherController,
                  decoration: InputDecoration(labelText: 'Nombre del Maestro'),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Por favor ingresa el nombre del maestro';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 20),
                TextButton(
                  onPressed: _pickDate,
                  child: Text(_selectedDate == null
                      ? 'Seleccionar Fecha'
                      : 'Fecha seleccionada: ${_selectedDate!.toLocal()}'),
                ),
                SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () {
                    if (_formKey.currentState!.validate() && _selectedDate != null) {
                      _saveAttendanceRecord();
                    } else if (_selectedDate == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Por favor selecciona una fecha')),
                      );
                    }
                  },
                  child: Text('Guardar Registro'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Formulario para agregar un nuevo alumno
class AddStudent extends StatefulWidget {
  @override
  _AddStudentState createState() => _AddStudentState();
}

class _AddStudentState extends State<AddStudent> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _careerController = TextEditingController();
  final TextEditingController _levelController = TextEditingController();
  final TextEditingController _matriculationController = TextEditingController();
  File? _image;
  final ImagePicker _picker = ImagePicker();

  // Función para tomar una foto
  Future<void> _takePicture() async {
    final pickedFile = await _picker.pickImage(source: ImageSource.camera);
    if (pickedFile != null) {
      _image = File(pickedFile.path);
      setState(() {});

      await _detectFaces(_image!); // Detectar rostros en la imagen
    }
  }

  // Función para detectar rostros
  Future<void> _detectFaces(File image) async {
    final inputImage = InputImage.fromFile(image);
    final faceDetector = GoogleMlKit.vision.faceDetector();
    final List<Face> faces = await faceDetector.processImage(inputImage);

    if (faces.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Rostro detectado')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se detectó ningún rostro, intenta nuevamente')),
      );
    }

    faceDetector.close();
  }

  // Función para guardar los datos del alumno en Firestore
  Future<void> _saveStudentData() async {
    try {
      FirebaseFirestore firestore = FirebaseFirestore.instance;
      await firestore.collection('Alumnos').doc(_matriculationController.text).set({
        'nombre': _nameController.text,
        'carrera': _careerController.text,
        'nivel': _levelController.text,
        'matricula': _matriculationController.text,
        'imagen': _image?.path ?? '', // Guardar la ruta de la imagen local
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Datos guardados con éxito')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al guardar los datos: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ElevatedButton.icon(
            icon: Icon(Icons.camera_alt),
            label: Text('Registrar Rasgo Facial'),
            onPressed: _takePicture,
          ),
          if (_image != null)
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  children: [
                    Image.file(_image!),
                    TextFormField(
                      controller: _nameController,
                      decoration: InputDecoration(labelText: 'Nombre Completo'),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Por favor ingresa un nombre';
                        }
                        return null;
                      },
                    ),
                    TextFormField(
                      controller: _careerController,
                      decoration: InputDecoration(labelText: 'Carrera'),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Por favor ingresa la carrera';
                        }
                        return null;
                      },
                    ),
                    TextFormField(
                      controller: _levelController,
                      decoration: InputDecoration(labelText: 'Nivel'),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Por favor ingresa el nivel';
                        }
                        return null;
                      },
                    ),
                    TextFormField(
                      controller: _matriculationController,
                      decoration: InputDecoration(labelText: 'Matrícula'),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Por favor ingresa la matrícula';
                        }
                        return null;
                      },
                    ),
                    SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () {
                        if (_formKey.currentState!.validate()) {
                          _saveStudentData();
                        }
                      },
                      child: Text('Guardar Alumno'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// Dialogo para editar un alumno
class EditStudentDialog extends StatefulWidget {
  final DocumentSnapshot student;

  EditStudentDialog(this.student);

  @override
  _EditStudentDialogState createState() => _EditStudentDialogState();
}

class _EditStudentDialogState extends State<EditStudentDialog> {
  late TextEditingController _nameController;
  late TextEditingController _careerController;
  late TextEditingController _levelController;
  late TextEditingController _matriculationController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.student['nombre']);
    _careerController = TextEditingController(text: widget.student['carrera']);
    _levelController = TextEditingController(text: widget.student['nivel']);
    _matriculationController = TextEditingController(text: widget.student['matricula']);
  }

  Future<void> _updateStudentData() async {
    try {
      await FirebaseFirestore.instance.collection('Alumnos').doc(widget.student.id).update({
        'nombre': _nameController.text,
        'carrera': _careerController.text,
        'nivel': _levelController.text,
        'matricula': _matriculationController.text,
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Datos actualizados con éxito')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al actualizar los datos: $e')),
      );
    }
  }
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Editar Alumno'),
      content: SingleChildScrollView(
        child: Column(
          children: [
            TextFormField(
              controller: _nameController,
              decoration: InputDecoration(labelText: 'Nombre Completo'),
            ),
            TextFormField(
              controller: _careerController,
              decoration: InputDecoration(labelText: 'Carrera'),
            ),
            TextFormField(
              controller: _levelController,
              decoration: InputDecoration(labelText: 'Nivel'),
            ),
            TextFormField(
              controller: _matriculationController,
              decoration: InputDecoration(labelText: 'Matrícula'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
          },
          child: Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: () {
            _updateStudentData();
          },
          child: Text('Guardar Cambios'),
        ),
      ],
    );
  }
}
