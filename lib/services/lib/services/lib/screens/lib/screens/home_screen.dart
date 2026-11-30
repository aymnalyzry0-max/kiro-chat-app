import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/user_model.dart';
import '../services/auth_service.dart';
import 'chat_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AuthService _authService = AuthService();

  Future<void> _copyCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم نسخ الرقم: $code')),
    );
  }

  Future<void> _showEditNameDialog(KiroUser currentUser) async {
    final controller = TextEditingController(text: currentUser.name);
    final formKey = GlobalKey<FormState>();
    bool saving = false;
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> saveName() async {
              if (!formKey.currentState!.validate()) return;
              setDialogState(() {
                saving = true;
                errorText = null;
              });
              try {
                await _authService.updateUserName(controller.text);
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                if (mounted) {
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    const SnackBar(content: Text('تم تحديث الاسم بنجاح')),
                  );
                }
              } catch (e) {
                setDialogState(() {
                  saving = false;
                  errorText = e.toString().replaceFirst('Exception: ', '');
                });
              }
            }

            return AlertDialog(
              title: const Text('تعديل الاسم'),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: controller,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'الاسم الجديد',
                        border: OutlineInputBorder(),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'أدخل الاسم الجديد';
                        }
                        return null;
                      },
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        errorText!,
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(dialogContext),
                  child: const Text('إلغاء'),
                ),
                ElevatedButton(
                  onPressed: saving ? null : saveName,
                  child: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('حفظ'),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();
  }

  Future<void> _showAddFriendDialog(KiroUser currentUser) async {
    final codeController = TextEditingController();
    bool searching = false;
    bool adding = false;
    String? errorMessage;
    KiroUser? foundUser;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> performSearch() async {
              final input = codeController.text.trim().toUpperCase();
              if (input.isEmpty) {
                setDialogState(() {
                  errorMessage = 'يرجى إدخال رقم التواصل مثل K-1234567890';
                  foundUser = null;
                });
                return;
              }

              setDialogState(() {
                searching = true;
                errorMessage = null;
                foundUser = null;
              });

              try {
                final result = await _authService.findUserByExactCode(input);
                if (result == null) {
                  setDialogState(() {
                    searching = false;
                    errorMessage = 'لم يتم العثور على مستخدم بهذا الرقم ($input).';
                  });
                } else {
                  setDialogState(() {
                    searching = false;
                    foundUser = result;
                  });
                }
              } catch (_) {
                setDialogState(() {
                  searching = false;
                  errorMessage = 'حدث خطأ أثناء البحث، حاول مرة أخرى.';
                });
              }
            }

            Future<void> saveFriend() async {
              if (foundUser == null) return;
              setDialogState(() {
                adding = true;
                errorMessage = null;
              });
              try {
                await _authService.addFriend(foundUser!);
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                if (mounted) {
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(content: Text('تمت إضافة ${foundUser!.name} إلى قائمة الأصدقاء')),
                  );
                }
              } catch (e) {
                setDialogState(() {
                  adding = false;
                  errorMessage = e.toString().replaceFirst('Exception: ', '');
                });
              }
            }

            return AlertDialog(
              title: const Text('إضافة صديق'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: codeController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'رقم التواصل',
                        hintText: 'مثال: K-1234567890',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: searching || adding ? null : performSearch,
                      icon: searching
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.search),
                      label: const Text('بحث'),
                    ),
                    if (errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        errorMessage!,
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                    ],
                    if (foundUser != null) ...[
                      const SizedBox(height: 14),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'الاسم: ${foundUser!.name}',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text('الرقم: ${foundUser!.kiroCode}'),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  onPressed: adding || foundUser!.uid == currentUser.uid
                                      ? null
                                      : saveFriend,
                                  icon: adding
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        )
                                      : const Icon(Icons.person_add),
                                  label: Text(
                                    foundUser!.uid == currentUser.uid
                                        ? 'هذا رقمك الشخصي'
                                        : 'حفظ كصديق',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: searching || adding ? null : () => Navigator.pop(dialogContext),
                  child: const Text('إغلاق'),
                ),
              ],
            );
          },
        );
      },
    );

    codeController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<KiroUser?>(
      stream: _authService.watchCurrentUserProfile(),
      builder: (context, snapshot) {
        final user = snapshot.data;

        return Scaffold(
          appBar: AppBar(
            title: const Text('كيرو · Kiro'),
            actions: [
              if (user != null)
                IconButton(
                  tooltip: 'تعديل الاسم',
                  icon: const Icon(Icons.edit),
                  onPressed: () => _showEditNameDialog(user),
                ),
            ],
          ),
          floatingActionButton: user == null
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _showAddFriendDialog(user),
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('إضافة صديق'),
                ),
          body: snapshot.connectionState == ConnectionState.waiting && user == null
              ? const Center(child: CircularProgressIndicator())
              : user == null
                  ? const Center(child: Text('تعذّر تحميل بيانات المستخدم'))
                  : Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Card(
                            elevation: 2,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          user.name,
                                          style: const TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'تعديل الاسم',
                                        icon: const Icon(Icons.edit_outlined),
                                        onPressed: () => _showEditNameDialog(user),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'رقم كيرو الخاص بك',
                                    style: TextStyle(color: Colors.black54),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Text(
                                        user.kiroCode,
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.0,
                                        ),
                                      ),
                                      const Spacer(),
                                      OutlinedButton.icon(
                                        onPressed: () => _copyCode(user.kiroCode),
                                        icon: const Icon(Icons.copy, size: 18),
                                        label: const Text('نسخ'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            'الأصدقاء والمحادثات',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Expanded(
                            child: StreamBuilder<List<KiroUser>>(
                              stream: _authService.watchFriends(),
                              builder: (context, friendsSnap) {
                                final friends = friendsSnap.data ?? const [];
                                if (friends.isEmpty) {
                                  return const Center(
                                    child: Text(
                                      'لا يوجد أصدقاء محفوظون بعد. اضغط «إضافة صديق» للبحث برقم K-XXXXXXXXXX.',
                                      textAlign: TextAlign.center,
                                    ),
                                  );
                                }
                                return ListView.separated(
                                  itemCount: friends.length,
                                  separatorBuilder: (_, __) => const Divider(height: 1),
                                  itemBuilder: (context, index) {
                                    final friend = friends[index];
                                    return ListTile(
                                      leading: CircleAvatar(
                                        child: Text(
                                          friend.name.isNotEmpty ? friend.name.characters.first : '؟',
                                        ),
                                      ),
                                      title: Text(friend.name),
                                      subtitle: Text(friend.kiroCode),
                                      trailing: const Icon(Icons.chat_bubble_outline),
                                      onTap: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute<void>(
                                            builder: (_) => ChatScreen(
                                              currentUser: user,
                                              peerUser: friend,
                                            ),
                                          ),
                                        );
                                      },
                                    );
                                  },
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
        );
      },
    );
  }
}
