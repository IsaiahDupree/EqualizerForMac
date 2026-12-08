import AVFoundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

struct CreatorRAWCameraView: UIViewControllerRepresentable {
    let onCapture: (URL?, Data?) -> Void

    func makeUIViewController(context: Context) -> CreatorRAWCameraViewController {
        CreatorRAWCameraViewController(onCapture: onCapture)
    }

    func updateUIViewController(_ controller: CreatorRAWCameraViewController, context: Context) {
        controller.onCapture = onCapture
    }
}

private final class CreatorRAWPreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

    var previewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }
}

final class CreatorRAWCameraViewController: UIViewController, AVCapturePhotoCaptureDelegate {
    var onCapture: (URL?, Data?) -> Void

    private let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private let sessionQueue = DispatchQueue(label: "com.isaiahdupree.creatorcapture.raw-session")
    private let photoQueue = DispatchQueue(label: "com.isaiahdupree.creatorcapture.raw-photo")
    private let statusLabel = UILabel()
    private let shutterButton = UIButton(type: .system)
    private let closeButton = UIButton(type: .system)
    private var rawPixelFormatType: OSType?
    private var rawFileType: AVFileType?
    private var isConfiguring = false
    private var isCaptureInProgress = false

    init(onCapture: @escaping (URL?, Data?) -> Void) {
        self.onCapture = onCapture
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private var previewLayer: AVCaptureVideoPreviewLayer {
        (view as! CreatorRAWPreviewView).previewLayer
    }

    override func loadView() {
        view = CreatorRAWPreviewView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        previewLayer.videoGravity = .resizeAspectFill
        configureControls()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        requestCameraAndConfigure()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        sessionQueue.async { [session] in
            if session.isRunning { session.stopRunning() }
        }
    }

    deinit {
        sessionQueue.async { [session] in
            if session.isRunning { session.stopRunning() }
        }
    }

    private func configureControls() {
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        closeButton.tintColor = .white
        closeButton.accessibilityLabel = "Close RAW camera"
        closeButton.addTarget(self, action: #selector(closeCamera), for: .touchUpInside)

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.text = "Preparing RAW camera…"
        statusLabel.textColor = .white
        statusLabel.font = .preferredFont(forTextStyle: .footnote)
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0
        statusLabel.backgroundColor = UIColor.black.withAlphaComponent(0.58)
        statusLabel.layer.cornerRadius = 10
        statusLabel.layer.masksToBounds = true

        shutterButton.translatesAutoresizingMaskIntoConstraints = false
        shutterButton.setTitle("Capture DNG", for: .normal)
        shutterButton.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        shutterButton.tintColor = .black
        shutterButton.backgroundColor = UIColor(red: 0.79, green: 0.88, blue: 0.66, alpha: 1)
        shutterButton.layer.cornerRadius = 31
        shutterButton.isEnabled = false
        shutterButton.addTarget(self, action: #selector(captureRAW), for: .touchUpInside)

        view.addSubview(closeButton)
        view.addSubview(statusLabel)
        view.addSubview(shutterButton)
        NSLayoutConstraint.activate([
            closeButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            closeButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            closeButton.widthAnchor.constraint(equalToConstant: 44),
            closeButton.heightAnchor.constraint(equalToConstant: 44),
            statusLabel.topAnchor.constraint(equalTo: closeButton.bottomAnchor, constant: 12),
            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 22),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -22),
            statusLabel.bottomAnchor.constraint(lessThanOrEqualTo: shutterButton.topAnchor, constant: -18),
            shutterButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            shutterButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -22),
            shutterButton.widthAnchor.constraint(equalToConstant: 170),
            shutterButton.heightAnchor.constraint(equalToConstant: 62)
        ])
    }

    private func requestCameraAndConfigure() {
        guard !isConfiguring, rawPixelFormatType == nil else { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self else { return }
                    if granted {
                        self.configureSession()
                    } else {
                        self.statusLabel.text = "Camera access is off. Allow it in Settings to capture a RAW photo."
                    }
                }
            }
        default:
            statusLabel.text = "Camera access is off. Allow it in Settings to capture a RAW photo."
        }
    }

    private func configureSession() {
        guard !isConfiguring, rawPixelFormatType == nil else { return }
        isConfiguring = true
        statusLabel.text = "Checking camera RAW support…"
        sessionQueue.async { [weak self] in
            guard let self else { return }
            var didBeginConfiguration = false
            do {
                guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
                        ?? AVCaptureDevice.default(for: .video) else {
                    throw CameraError.cameraUnavailable
                }
                let input = try AVCaptureDeviceInput(device: camera)
                self.session.beginConfiguration()
                didBeginConfiguration = true
                if self.session.canSetSessionPreset(.photo) {
                    self.session.sessionPreset = .photo
                }
                guard self.session.canAddInput(input) else { throw CameraError.cameraUnavailable }
                self.session.addInput(input)
                guard self.session.canAddOutput(self.photoOutput) else { throw CameraError.cameraUnavailable }
                self.session.addOutput(self.photoOutput)
                self.photoOutput.maxPhotoQualityPrioritization = .quality
                if let largestDimensions = camera.activeFormat.supportedMaxPhotoDimensions.max(by: { lhs, rhs in
                    Int64(lhs.width) * Int64(lhs.height) < Int64(rhs.width) * Int64(rhs.height)
                }) {
                    self.photoOutput.maxPhotoDimensions = largestDimensions
                }

                guard let dngType = self.photoOutput.availableRawPhotoFileTypes.first(where: { $0 == .dng }),
                      let rawPixelFormat = self.photoOutput.supportedRawPhotoPixelFormatTypes(for: dngType).first else {
                    throw CameraError.rawNotSupported
                }
                self.session.commitConfiguration()
                didBeginConfiguration = false
                self.session.startRunning()
                DispatchQueue.main.async {
                    self.rawPixelFormatType = rawPixelFormat
                    self.rawFileType = dngType
                    self.isConfiguring = false
                    self.previewLayer.session = self.session
                    self.statusLabel.text = "RAW DNG · Original file stays in Creator Capture until you share it."
                    self.shutterButton.isEnabled = true
                }
            } catch {
                if didBeginConfiguration { self.session.commitConfiguration() }
                DispatchQueue.main.async {
                    self.isConfiguring = false
                    self.statusLabel.text = error.localizedDescription
                    self.shutterButton.isEnabled = false
                }
            }
        }
    }

    @objc private func closeCamera() {
        onCapture(nil, nil)
    }

    @objc private func captureRAW() {
        guard !isCaptureInProgress,
              let rawPixelFormatType,
              let rawFileType else { return }
        isCaptureInProgress = true
        shutterButton.isEnabled = false
        statusLabel.text = "Capturing RAW DNG…"
        let settings = AVCapturePhotoSettings(
            rawPixelFormatType: rawPixelFormatType,
            rawFileType: rawFileType,
            processedFormat: nil,
            processedFileType: nil
        )
        settings.photoQualityPrioritization = .quality
        settings.maxPhotoDimensions = photoOutput.maxPhotoDimensions
        photoOutput.capturePhoto(with: settings, delegate: self)
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        if let error {
            finishCapture(with: error.localizedDescription)
            return
        }
        guard photo.isRawPhoto, let data = photo.fileDataRepresentation(), !data.isEmpty else {
            finishCapture(with: CameraError.rawCaptureFailed.localizedDescription)
            return
        }

        let destination = FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString)
            .appendingPathExtension("dng")
        do {
            try data.write(to: destination, options: [.atomic, .completeFileProtection])
        } catch {
            finishCapture(with: error.localizedDescription)
            return
        }
        let preview = makePreviewJPEG(photo: photo, rawData: data)
        DispatchQueue.main.async { [weak self] in
            self?.onCapture(destination, preview)
        }
    }

    private func makePreviewJPEG(photo: AVCapturePhoto, rawData: Data) -> Data? {
        let sourceOptions = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 1600
        ] as CFDictionary
        let image = CGImageSourceCreateWithData(rawData as CFData, nil)
            .flatMap { CGImageSourceCreateThumbnailAtIndex($0, 0, sourceOptions) }
            ?? photo.previewCGImageRepresentation()
            ?? photo.cgImageRepresentation()
        guard let image else { return nil }

        let outputData = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(outputData, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.88] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return outputData as Data
    }

    private func finishCapture(with message: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isCaptureInProgress = false
            self.statusLabel.text = message
            self.shutterButton.isEnabled = self.rawPixelFormatType != nil
        }
    }

    private enum CameraError: LocalizedError {
        case cameraUnavailable
        case rawNotSupported
        case rawCaptureFailed

        var errorDescription: String? {
            switch self {
            case .cameraUnavailable:
                return "Creator Capture couldn't configure the back camera."
            case .rawNotSupported:
                return "This camera doesn't expose RAW DNG capture through AVFoundation. Use Take Photo or import a RAW file into RAW Studio."
            case .rawCaptureFailed:
                return "The camera didn't return a usable RAW DNG file. Try another capture."
            }
        }
    }
}
