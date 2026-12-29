// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'business_profile_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class BusinessProfileAdapter extends TypeAdapter<BusinessProfile> {
  @override
  final int typeId = 10;

  @override
  BusinessProfile read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return BusinessProfile(
      userId: fields[0] as String,
      garageName: fields[1] as String,
      tagline: fields[2] as String?,
      contactNumber: fields[3] as String,
      altContactNumber: fields[4] as String?,
      email: fields[5] as String?,
      address: fields[6] as String,
      isGstRegistered: fields[7] as bool? ?? false,
      gstin: fields[8] as String?,
      panNumber: fields[9] as String?,
      bankName: fields[10] as String?,
      accountHolderName: fields[11] as String?,
      accountNumber: fields[12] as String?,
      ifscCode: fields[13] as String?,
      logoUrl: fields[14] as String?,
      localLogoPath: fields[15] as String?,
      signatureUrl: fields[16] as String?,
      localSignaturePath: fields[17] as String?,
      createdAt: fields[18] as DateTime?,
      updatedAt: fields[19] as DateTime?,
      syncStatus: fields[20] as SyncStatus? ?? SyncStatus.pending,
    );
  }

  @override
  void write(BinaryWriter writer, BusinessProfile obj) {
    writer
      ..writeByte(21)
      ..writeByte(0)
      ..write(obj.userId)
      ..writeByte(1)
      ..write(obj.garageName)
      ..writeByte(2)
      ..write(obj.tagline)
      ..writeByte(3)
      ..write(obj.contactNumber)
      ..writeByte(4)
      ..write(obj.altContactNumber)
      ..writeByte(5)
      ..write(obj.email)
      ..writeByte(6)
      ..write(obj.address)
      ..writeByte(7)
      ..write(obj.isGstRegistered)
      ..writeByte(8)
      ..write(obj.gstin)
      ..writeByte(9)
      ..write(obj.panNumber)
      ..writeByte(10)
      ..write(obj.bankName)
      ..writeByte(11)
      ..write(obj.accountHolderName)
      ..writeByte(12)
      ..write(obj.accountNumber)
      ..writeByte(13)
      ..write(obj.ifscCode)
      ..writeByte(14)
      ..write(obj.logoUrl)
      ..writeByte(15)
      ..write(obj.localLogoPath)
      ..writeByte(16)
      ..write(obj.signatureUrl)
      ..writeByte(17)
      ..write(obj.localSignaturePath)
      ..writeByte(18)
      ..write(obj.createdAt)
      ..writeByte(19)
      ..write(obj.updatedAt)
      ..writeByte(20)
      ..write(obj.syncStatus);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BusinessProfileAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
