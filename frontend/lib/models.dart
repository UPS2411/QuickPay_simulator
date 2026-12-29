class User {
  User({required this.id, required this.username, required this.name, required this.image, this.balance = 0});

  factory User.fromJson(Map<String, dynamic> j) => User(
        id: j['user_id'] as int,
        username: j['username'] as String,
        name: j['name'] as String,
        image: (j['profile_image'] as int?) ?? 1,
        balance: (j['balance'] as int?) ?? 0,
      );

  final int id;
  final String username;
  final String name;
  final int image;
  final int balance;
}

class Tx {
  Tx({
    required this.id,
    required this.senderId,
    required this.amount,
    required this.method,
    required this.status,
    required this.time,
    this.senderUsername,
    this.senderName,
    this.senderImage,
    this.receiverUsername,
    this.receiverName,
    this.receiverImage,
  });

  factory Tx.fromJson(Map<String, dynamic> j) => Tx(
        id: j['transaction_id'] as int,
        senderId: j['sender_id'] as int,
        amount: j['amount'] as int,
        method: j['payment_method'] as String,
        status: j['status'] as String,
        // The server sends UTC as "YYYY-MM-DD HH:MM:SS"
        time: DateTime.parse('${(j['created_at'] as String).replaceFirst(' ', 'T')}Z').toLocal(),
        senderUsername: j['sender_username'] as String?,
        senderName: j['sender_name'] as String?,
        senderImage: j['sender_image'] as int?,
        receiverUsername: j['receiver_username'] as String?,
        receiverName: j['receiver_name'] as String?,
        receiverImage: j['receiver_image'] as int?,
      );

  final int id;
  final int senderId;
  final int amount;
  final String method;
  final String status;
  final DateTime time;
  final String? senderUsername, senderName, receiverUsername, receiverName;
  final int? senderImage, receiverImage;

  bool get success => status == 'SUCCESS';
  bool sentBy(int userId) => senderId == userId;

  String otherName(int me) => (sentBy(me) ? receiverName : senderName) ?? 'Unknown';
  String otherUsername(int me) => (sentBy(me) ? receiverUsername : senderUsername) ?? '';
  int? otherImage(int me) => sentBy(me) ? receiverImage : senderImage;

  String get methodLabel => switch (method) {
        'USERNAME' => 'Username',
        'QR' => 'QR scan',
        'QR_REQUEST' => 'Payment request',
        'CARD' => 'Card',
        _ => method,
      };
}
