class UserModel {
  final String id;
  final String name;
  final String phone;
  final String email;
  final String authProvider;
  final String firebaseUid;
  final String profilePic;
  final String emergencyContact;
  final bool isLicenseVerified;
  final bool isDriver;
  final bool isAdmin;
  final String gender;
  final String homeArea;
  final bool showPhone;
  final String language;
  final DateTime createdAt;

  UserModel({
    required this.id,
    required this.name,
    required this.phone,
    this.email = '',
    this.authProvider = '',
    this.firebaseUid = '',
    this.profilePic = '',
    this.emergencyContact = '',
    this.isLicenseVerified = false,
    this.isDriver = false,
    this.isAdmin = false,
    this.gender = '',
    this.homeArea = '',
    this.showPhone = false,
    this.language = 'English',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'email': email,
    'authProvider': authProvider,
    'firebaseUid': firebaseUid,
    'profilePic': profilePic,
    'emergencyContact': emergencyContact,
    'isLicenseVerified': isLicenseVerified,
    'isDriver': isDriver,
    'isAdmin': isAdmin,
    'gender': gender,
    'homeArea': homeArea,
    'showPhone': showPhone,
    'language': language,
    'createdAt': createdAt.toIso8601String(),
  };

  factory UserModel.fromJson(Map<String, dynamic> json) => UserModel(
    id: json['id'],
    name: json['name'] ?? '',
    phone: json['phone'] ?? '',
    email: json['email'] ?? '',
    authProvider: json['authProvider'] ?? '',
    firebaseUid: json['firebaseUid'] ?? '',
    profilePic: json['profilePic'] ?? '',
    emergencyContact: json['emergencyContact'] ?? '',
    isLicenseVerified: json['isLicenseVerified'] ?? false,
    isDriver: json['isDriver'] ?? false,
    isAdmin: json['isAdmin'] ?? false,
    gender: json['gender'] ?? '',
    homeArea: json['homeArea'] ?? '',
    showPhone: json['showPhone'] ?? false,
    language: json['language'] ?? 'English',
    createdAt: json['createdAt'] != null ? DateTime.parse(json['createdAt']) : null,
  );

  UserModel copyWith({
    String? name,
    String? email,
    String? authProvider,
    String? firebaseUid,
    String? profilePic,
    String? emergencyContact,
    bool? isLicenseVerified,
    bool? isDriver,
    bool? isAdmin,
    String? gender,
    String? homeArea,
    bool? showPhone,
    String? language,
  }) => UserModel(
    id: id,
    phone: phone,
    name: name ?? this.name,
    email: email ?? this.email,
    authProvider: authProvider ?? this.authProvider,
    firebaseUid: firebaseUid ?? this.firebaseUid,
    profilePic: profilePic ?? this.profilePic,
    emergencyContact: emergencyContact ?? this.emergencyContact,
    isLicenseVerified: isLicenseVerified ?? this.isLicenseVerified,
    isDriver: isDriver ?? this.isDriver,
    isAdmin: isAdmin ?? this.isAdmin,
    gender: gender ?? this.gender,
    homeArea: homeArea ?? this.homeArea,
    showPhone: showPhone ?? this.showPhone,
    language: language ?? this.language,
    createdAt: createdAt,
  );
}
