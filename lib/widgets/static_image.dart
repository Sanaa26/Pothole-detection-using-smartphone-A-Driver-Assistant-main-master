import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_tflite/flutter_tflite.dart';


class StaticImage extends StatefulWidget {
  @override
  _StaticImageState createState() => _StaticImageState();
}

class _StaticImageState extends State<StaticImage> {
  File? _image;
  List<dynamic>? _recognitions;
  bool? _busy;
  double? _imageWidth, _imageHeight;
  int inferenceTime = 0;
  int preProcessingTime = 0;
  final picker = ImagePicker();

  // Load the TFLite model
  Future<void> loadTfModel() async {
    try {
      await Tflite.loadModel(
        model: "assets/chitholian_potholes.tflite",
        labels: "assets/potholes.txt",
        isAsset: true,
        isModelTf1: true,
      );
    } catch (e) {
      print("Failed to load the model: $e");
    }
  }

  // Set recognitions from model inference
  void setRecognitions(List<dynamic> recognitions) {
    setState(() {
      _recognitions = recognitions;
      recognitions.forEach((element) {
        inferenceTime = element["inferenceTime"];
        preProcessingTime = element["preProcessingTime"];
      });
    });
  }

  // Detect objects in the image
  Future<void> detectObject(File image) async {
    try {
      var recognitions = await Tflite.detectObjectOnImage(
        path: image.path,
        model: "SSDMobileNet",
        imageMean: 127.5,
        imageStd: 127.5,
        threshold: 0.4,
        numResultsPerClass: 10,
        asynch: true,
      );

      FileImage(image)
          .resolve(ImageConfiguration())
          .addListener((ImageStreamListener((ImageInfo info, bool _) {
        setState(() {
          _imageWidth = info.image.width.toDouble();
          _imageHeight = info.image.height.toDouble();
        });
      })));

      setRecognitions(recognitions!);
    } catch (e) {
      print("Failed to detect objects: $e");
    }
  }

  @override
  void initState() {
    super.initState();
    _busy = true;
    loadTfModel().then((val) {
      setState(() {
        _busy = false;
      });
    });
  }

  // Render bounding boxes over detected objects
  List<Widget> renderBoxes(Size screen) {
    if (_recognitions == null || _imageWidth == null || _imageHeight == null) {
      return [];
    }

    double factorX = screen.width;
    double factorY = _imageHeight! / _imageHeight! * screen.width;
    Color blue = Colors.blue;

    return _recognitions!.map((re) {
      return Positioned(
        left: re["rect"]["x"] * factorX,
        top: re["rect"]["y"] * factorY,
        width: re["rect"]["w"] * factorX,
        height: re["rect"]["h"] * factorY,
        child: ((re["confidenceInClass"] > 0.50))
            ? Container(
          decoration: BoxDecoration(
              border: Border.all(
                color: blue,
                width: 3,
              )),
          child: Text(
            "${re["detectedClass"]} ${(re["confidenceInClass"] * 100).toStringAsFixed(0)}%",
            style: TextStyle(
              background: Paint()..color = blue,
              color: Colors.white,
              fontSize: 15,
            ),
          ),
        )
            : Container(),
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    Size size = MediaQuery.of(context).size;

    List<Widget> stackChildren = [];

    stackChildren.add(Align(
      alignment: Alignment.center,
      child: _image == null
          ? Container(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const <Widget>[
            Text(
              "Please Select an Image",
              style: TextStyle(
                fontSize: 20,
              ),
            ),
          ],
        ),
      )
          : Image.file(_image!),
    ));
    if (_image != null) {
      stackChildren.add(Align(
        alignment: Alignment.topCenter,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Padding(
            padding:
            const EdgeInsets.only(bottom: 8, right: 8, left: 10, top: 16),
            child: Text(
              'Pre-Processing Time: $preProcessingTime',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18),
              textAlign: TextAlign.center,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8, right: 8, top: 16),
            child: Text(
              'Inference Time: $inferenceTime',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18),
              textAlign: TextAlign.center,
            ),
          ),
        ]),
      ));
    }

    stackChildren.addAll(renderBoxes(size));

    if (_busy!) {
      stackChildren.add(const Center(
        child: CircularProgressIndicator(),
      ));
    }

    return SafeArea(
      top: false,
      child: Scaffold(
        appBar: AppBar(
          title: const Text("SpotHole"),
        ),
        floatingActionButton: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            FloatingActionButton(
              heroTag: "Fltbtn1",
              onPressed: getImageFromGallery,
              child: const Icon(Icons.photo),
            ),
          ],
        ),
        body: Container(
          alignment: Alignment.center,
          child: Stack(
            children: stackChildren,
          ),
        ),
      ),
    );
  }

  // Get image from camera and detect objects
  Future<void> getImageFromCamera() async {
    final pickedFile = await picker.pickImage(source: ImageSource.camera);

    setState(() {
      if (pickedFile != null) {
        _image = File(pickedFile.path);
        detectObject(_image!);
      } else {
        print("No image Selected");
      }
    });
  }

  // Get image from gallery and detect objects
  Future<void> getImageFromGallery() async {
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    setState(() {
      if (pickedFile != null) {
        _image = File(pickedFile.path);
        detectObject(_image!);
      } else {
        print("No image Selected");
      }
    });
  }
}
