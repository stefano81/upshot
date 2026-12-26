# Upload-screening model

`models/efficientdet_lite0.tflite` is Google's MediaPipe
EfficientDet-Lite0 object detector, used by #121 only for the COCO
`person` class. It runs on-device through the `object_detection`
package; no image or inference request leaves the phone.

- Source: <https://storage.googleapis.com/mediapipe-models/object_detector/efficientdet_lite0/float32/1/efficientdet_lite0.tflite>
- Bundled by: `dart run object_detection:download_models --models efficientdet_lite0.tflite`
- Size: 13,836,895 bytes (13.8 MB), float32, 320×320 input
- SHA-256: `40338edf5ec70d43e318b0a716a84d4564cd1802759a7a07170c7e43796dbf58`
- License: Apache License 2.0, © Google LLC. The model is
  redistributed unmodified as part of MediaPipe. The `object_detection`
  package registers its model NOTICE on Flutter's license page; the
  package's own source is also Apache-2.0.
- Training data: COCO; annotations are CC BY 4.0 and the images
  retain their individual licenses.
- Reference: Mingxing Tan, Ruoming Pang, Quoc V. Le, “EfficientDet:
  Scalable and Efficient Object Detection,” CVPR 2020,
  <https://arxiv.org/abs/1911.09070>.

The app deliberately uses the float32 artifact rather than owning a
quantized decoder: the package validates the model contract and
anchor decoding. Screening is lazy and batched per queue pass, and
the model is released after the batch; see
`docs/DATA_SERVICE.md`, “On-device upload screening (#121).”