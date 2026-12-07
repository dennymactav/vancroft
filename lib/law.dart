// import 'package:flutter/material.dart';
// import 'package:vancroft/utilities/size.dart';

// class LegalApp extends StatelessWidget {
//   const LegalApp({super.key});

//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       debugShowCheckedModeBanner: false,
//       theme: ThemeData(
//         fontFamily: 'Roboto',
//         scaffoldBackgroundColor: const Color(0xFFF4F5F7),
//         useMaterial3: true,
//       ),
//       home: const HomeScreen(),
//     );
//   }
// }

// class HomeScreen extends StatefulWidget {
//   const HomeScreen({super.key});

//   @override
//   State<HomeScreen> createState() => _HomeScreenState();
// }

// class _HomeScreenState extends State<HomeScreen> {
//   int _selectedCategory = 0;
//   int _bannerIndex = 3;
//   int _navIndex = 0;

//   final List<String> _categories = const [
//     'Criminal Law',
//     'Family Law',
//     'Civil Law',
//     'Property',
//   ];

//   List<Map<dynamic, dynamic>> menu = [
//     {"desc": "Pusat data", "img": "stock.png"},
//     {"desc": "Edukasi Hukum", "img": "profit.png"},
//     {"desc": "Berita Hukum", "img": "newspaper.png"},
//     {"desc": "Katalog", "img": "stack-books.png"},
//     {"desc": "Produk", "img": "Produk.png"},
//     {"desc": "Trending", "img": "highvalue.png"},
//     {"desc": "Reward", "img": "gift.png"},
//     {"desc": "Partnership", "img": "Group.png"},
//   ];

//   Widget gridMenu() {
//     final size = AppSize(context);

//     return Container(
//       height: size.height * 0.5,
//       color: const Color.fromARGB(255, 25, 80, 27),
//       //top: topMenu,
//       child: Column(
//         // padding: EdgeInsets.fromLTRB(0, 0, 0, 0),
//         children: [
//           Container(color: Colors.white),
//           SizedBox(height: size.hp(5)),
//           Container(
//             height: size.height * 0.3,
//             decoration: const BoxDecoration(
//               borderRadius: BorderRadius.only(
//                 topLeft: Radius.circular(15),
//                 topRight: Radius.circular(15),
//               ),
//               color: Colors.white,
//             ),
//             child: Container(
//               margin: const EdgeInsets.symmetric(vertical: 20),
//               child: GridView.builder(
//                 shrinkWrap: true,
//                 primary: false,
//                 padding: const EdgeInsets.symmetric(horizontal: 5),
//                 physics: const NeverScrollableScrollPhysics(),
//                 gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
//                   crossAxisCount: 4,
//                   childAspectRatio:
//                       MediaQuery.sizeOf(context).width / (size.height * 0.45),
//                 ),
//                 itemCount: menu.length,
//                 itemBuilder: (BuildContext context, int index) {
//                   Map data = menu[index];
//                   int idx = index;

//                   return GestureDetector(
//                     onTap: () {},
//                     child: Column(
//                       mainAxisAlignment: MainAxisAlignment.end,
//                       crossAxisAlignment: CrossAxisAlignment.center,
//                       mainAxisSize: MainAxisSize.min,
//                       children: [
//                         Image.asset("assets/image/${data['img']}", scale: 0.2),
//                         Text(
//                           "${data['desc']}",
//                           style: TextStyle(fontSize: 15, height: 2),
//                         ),
//                         // SizedBox(
//                         //   height: filtWidth >= 1280
//                         //       ? 70
//                         //       : 50,
//                         // ),
//                         //here
//                         //SizedBox(height: spc),

//                         /*idx <= 3
//                                               ? const SizedBox(
//                                                   height: 20,
//                                                 )
//                                               : const SizedBox(
//                                                   height: 10),*/
//                       ],
//                     ),
//                   );
//                 },
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       body: SafeArea(
//         child: CustomScrollView(
//           slivers: [
//             SliverToBoxAdapter(child: _buildTopBar()),
//             SliverToBoxAdapter(child: _buildSearchBar()),
//             SliverToBoxAdapter(child: _buildBanner()),
//             SliverToBoxAdapter(child: gridMenu()),
//             SliverToBoxAdapter(child: _buildCategoryChips()),
//             SliverPadding(
//               padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
//               sliver: SliverList(
//                 delegate: SliverChildListDelegate([
//                   LawyerCard(
//                     imageUrl:
//                         'https://images.unsplash.com/photo-1594751543129-6701ad444259?w=600',
//                     name: 'Noura Ahmed',
//                     cases: '148+ Successful Cases',
//                     time: '30-40 min',
//                     location: 'Business Bay, Dubai',
//                     rating: '4.5 stars',
//                     price: '\$499',
//                     showSocials: true,
//                   ),
//                   const SizedBox(height: 16),
//                   LawyerCard(
//                     imageUrl:
//                         'https://images.unsplash.com/photo-1556157382-97eda2d62296?w=600',
//                     name: 'Alan Dershowitz',
//                     cases: '118+ Successful Cases',
//                     time: '30-40 min',
//                     location: 'Jumeirah, Dubai',
//                     rating: '4.8 stars',
//                     price: '\$599',
//                     showSocials: false,
//                   ),
//                 ]),
//               ),
//             ),
//           ],
//         ),
//       ),
//       bottomNavigationBar: _buildBottomNav(),
//     );
//   }

//   // ---------------- Top bar ----------------
//   Widget _buildTopBar() {
//     return Padding(
//       padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
//       child: Row(
//         children: [
//           Expanded(
//             child: Container(
//               padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
//               decoration: BoxDecoration(
//                 color: Colors.white,
//                 borderRadius: BorderRadius.circular(30),
//                 boxShadow: [
//                   BoxShadow(
//                     color: Colors.black.withOpacity(0.04),
//                     blurRadius: 6,
//                     offset: const Offset(0, 2),
//                   ),
//                 ],
//               ),
//               child: Row(
//                 children: [
//                   const CircleAvatar(
//                     radius: 20,
//                     backgroundImage: NetworkImage(
//                       'https://randomuser.me/api/portraits/men/32.jpg',
//                     ),
//                   ),
//                   const SizedBox(width: 10),
//                   const Expanded(
//                     child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.start,
//                       mainAxisSize: MainAxisSize.min,
//                       children: [
//                         Text(
//                           'Dhaval Patel',
//                           style: TextStyle(
//                             fontWeight: FontWeight.bold,
//                             fontSize: 15,
//                           ),
//                         ),
//                         Text(
//                           'United Arab Emirates',
//                           style: TextStyle(color: Colors.grey, fontSize: 12),
//                         ),
//                       ],
//                     ),
//                   ),
//                   const Icon(Icons.keyboard_arrow_down, color: Colors.grey),
//                 ],
//               ),
//             ),
//           ),
//           const SizedBox(width: 12),
//           Stack(
//             clipBehavior: Clip.none,
//             children: [
//               Container(
//                 padding: const EdgeInsets.all(12),
//                 decoration: const BoxDecoration(
//                   color: Colors.white,
//                   shape: BoxShape.circle,
//                 ),
//                 child: const Icon(
//                   Icons.notifications,
//                   color: Color(0xFFF2A93B),
//                 ),
//               ),
//               Positioned(
//                 right: 8,
//                 top: 8,
//                 child: Container(
//                   width: 9,
//                   height: 9,
//                   decoration: const BoxDecoration(
//                     color: Colors.red,
//                     shape: BoxShape.circle,
//                   ),
//                 ),
//               ),
//             ],
//           ),
//         ],
//       ),
//     );
//   }

//   // ---------------- Search bar ----------------
//   Widget _buildSearchBar() {
//     return Padding(
//       padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
//       child: Row(
//         children: [
//           Expanded(
//             child: Container(
//               padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
//               decoration: BoxDecoration(
//                 color: Colors.white,
//                 borderRadius: BorderRadius.circular(16),
//               ),
//               child: const Row(
//                 children: [
//                   Icon(Icons.search, color: Colors.grey),
//                   SizedBox(width: 10),
//                   Text(
//                     'Search legal topics...',
//                     style: TextStyle(color: Colors.grey, fontSize: 15),
//                   ),
//                 ],
//               ),
//             ),
//           ),
//           const SizedBox(width: 10),
//           Container(
//             padding: const EdgeInsets.all(14),
//             decoration: BoxDecoration(
//               color: Colors.white,
//               borderRadius: BorderRadius.circular(16),
//             ),
//             child: const Icon(Icons.tune, color: Colors.black87),
//           ),
//         ],
//       ),
//     );
//   }

//   // ---------------- Banner ----------------
//   Widget _buildBanner() {
//     return Padding(
//       padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
//       child: Container(
//         height: 260,
//         decoration: BoxDecoration(
//           color: const Color(0xFFE7EEFB),
//           borderRadius: BorderRadius.circular(20),
//         ),
//         clipBehavior: Clip.antiAlias,
//         child: Stack(
//           children: [
//             Positioned(
//               left: 0,
//               bottom: 0,
//               child: Image.network(
//                 'https://images.unsplash.com/photo-1568992687947-868a62a9f521?w=500',
//                 height: 260,
//                 width: 190,
//                 fit: BoxFit.cover,
//               ),
//             ),
//             Padding(
//               padding: const EdgeInsets.fromLTRB(0, 24, 20, 0),
//               child: Align(
//                 alignment: Alignment.topRight,
//                 child: SizedBox(
//                   width: 210,
//                   child: Column(
//                     crossAxisAlignment: CrossAxisAlignment.end,
//                     children: [
//                       const Text(
//                         'Criminal Defense',
//                         textAlign: TextAlign.right,
//                         style: TextStyle(
//                           fontSize: 22,
//                           fontWeight: FontWeight.bold,
//                         ),
//                       ),
//                       const SizedBox(height: 6),
//                       const Text(
//                         'Find trusted lawyers for criminal cases',
//                         textAlign: TextAlign.right,
//                         style: TextStyle(color: Colors.grey, fontSize: 12),
//                       ),
//                       const SizedBox(height: 20),
//                       const Text(
//                         '72+',
//                         style: TextStyle(
//                           fontSize: 26,
//                           fontWeight: FontWeight.bold,
//                           color: Color(0xFF3F7BF0),
//                         ),
//                       ),
//                       const Text(
//                         'Expert lawyers',
//                         style: TextStyle(color: Colors.grey, fontSize: 12),
//                       ),
//                     ],
//                   ),
//                 ),
//               ),
//             ),
//             Positioned(
//               bottom: 12,
//               right: 20,
//               child: Row(
//                 children: List.generate(5, (i) {
//                   final active = i == _bannerIndex;
//                   return Container(
//                     margin: const EdgeInsets.symmetric(horizontal: 3),
//                     width: active ? 8 : 6,
//                     height: active ? 8 : 6,
//                     decoration: BoxDecoration(
//                       color: active ? Colors.black : Colors.black26,
//                       shape: BoxShape.circle,
//                     ),
//                   );
//                 }),
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   // ---------------- Category chips ----------------
//   Widget _buildCategoryChips() {
//     return SizedBox(
//       height: 56,
//       child: ListView.separated(
//         scrollDirection: Axis.horizontal,
//         padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
//         itemCount: _categories.length,
//         separatorBuilder: (_, __) => const SizedBox(width: 10),
//         itemBuilder: (context, index) {
//           final selected = index == _selectedCategory;
//           return GestureDetector(
//             onTap: () => setState(() => _selectedCategory = index),
//             child: Container(
//               alignment: Alignment.center,
//               padding: const EdgeInsets.symmetric(horizontal: 22),
//               decoration: BoxDecoration(
//                 color: Colors.white,
//                 borderRadius: BorderRadius.circular(30),
//                 border: Border.all(
//                   color: selected ? const Color(0xFF3F7BF0) : Colors.white,
//                   width: 1.5,
//                 ),
//               ),
//               child: Text(
//                 _categories[index],
//                 style: TextStyle(
//                   color: selected ? const Color(0xFF3F7BF0) : Colors.black87,
//                   fontWeight: FontWeight.w600,
//                   fontSize: 15,
//                 ),
//               ),
//             ),
//           );
//         },
//       ),
//     );
//   }

//   // ---------------- Bottom nav ----------------
//   Widget _buildBottomNav() {
//     final items = [
//       (Icons.home, 'Home'),
//       (Icons.chat_bubble_outline, 'Message'),
//       (Icons.calendar_today_outlined, 'Appointment'),
//       (Icons.person_outline, 'Profile'),
//     ];

//     return Container(
//       margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
//       padding: const EdgeInsets.symmetric(vertical: 12),
//       decoration: BoxDecoration(
//         color: Colors.black,
//         borderRadius: BorderRadius.circular(30),
//       ),
//       child: Row(
//         mainAxisAlignment: MainAxisAlignment.spaceEvenly,
//         children: List.generate(items.length, (index) {
//           final selected = index == _navIndex;
//           final (icon, label) = items[index];
//           return GestureDetector(
//             onTap: () => setState(() => _navIndex = index),
//             child: Column(
//               mainAxisSize: MainAxisSize.min,
//               children: [
//                 Icon(
//                   icon,
//                   color: selected ? Colors.white : Colors.grey,
//                   size: 24,
//                 ),
//                 const SizedBox(height: 4),
//                 Text(
//                   label,
//                   style: TextStyle(
//                     color: selected ? Colors.white : Colors.grey,
//                     fontSize: 11,
//                   ),
//                 ),
//               ],
//             ),
//           );
//         }),
//       ),
//     );
//   }
// }

// // ---------------- Lawyer Card ----------------
// class LawyerCard extends StatelessWidget {
//   final String imageUrl;
//   final String name;
//   final String cases;
//   final String time;
//   final String location;
//   final String rating;
//   final String price;
//   final bool showSocials;

//   const LawyerCard({
//     super.key,
//     required this.imageUrl,
//     required this.name,
//     required this.cases,
//     required this.time,
//     required this.location,
//     required this.rating,
//     required this.price,
//     this.showSocials = false,
//   });

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       padding: const EdgeInsets.all(16),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(20),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.black.withOpacity(0.03),
//             blurRadius: 10,
//             offset: const Offset(0, 4),
//           ),
//         ],
//       ),
//       child: Row(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Expanded(
//             flex: 6,
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Container(
//                   padding: const EdgeInsets.symmetric(
//                     horizontal: 12,
//                     vertical: 6,
//                   ),
//                   decoration: BoxDecoration(
//                     color: const Color(0xFFF0F1F3),
//                     borderRadius: BorderRadius.circular(20),
//                   ),
//                   child: Text(
//                     cases,
//                     style: const TextStyle(fontSize: 12, color: Colors.black87),
//                   ),
//                 ),
//                 const SizedBox(height: 10),
//                 Text(
//                   name,
//                   style: const TextStyle(
//                     fontSize: 20,
//                     fontWeight: FontWeight.bold,
//                   ),
//                 ),
//                 const SizedBox(height: 10),
//                 _infoRow(Icons.access_time, time),
//                 const SizedBox(height: 6),
//                 _infoRow(Icons.location_on_outlined, location),
//                 const SizedBox(height: 6),
//                 Row(
//                   children: [
//                     const Icon(Icons.star, color: Colors.amber, size: 16),
//                     const SizedBox(width: 4),
//                     Text(
//                       rating,
//                       style: const TextStyle(
//                         fontSize: 12,
//                         color: Colors.black87,
//                       ),
//                     ),
//                     const Text('  •  ', style: TextStyle(color: Colors.grey)),
//                     Text(
//                       price,
//                       style: const TextStyle(
//                         fontSize: 12,
//                         fontWeight: FontWeight.w600,
//                       ),
//                     ),
//                   ],
//                 ),
//                 if (showSocials) ...[
//                   const SizedBox(height: 12),
//                   Row(
//                     children: [
//                       _socialIcon(Icons.facebook),
//                       const SizedBox(width: 8),
//                       _socialIcon(Icons.camera_alt_outlined),
//                       const SizedBox(width: 8),
//                       _socialIcon(Icons.close),
//                       const SizedBox(width: 8),
//                       _socialIcon(Icons.link),
//                       const SizedBox(width: 8),
//                       _socialIcon(Icons.chat_bubble_outline),
//                     ],
//                   ),
//                 ],
//               ],
//             ),
//           ),
//           const SizedBox(width: 12),
//           Expanded(
//             flex: 5,
//             child: ClipRRect(
//               borderRadius: BorderRadius.circular(16),
//               child: Image.network(imageUrl, height: 200, fit: BoxFit.cover),
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _infoRow(IconData icon, String text) {
//     return Row(
//       children: [
//         Container(
//           padding: const EdgeInsets.all(4),
//           decoration: BoxDecoration(
//             shape: BoxShape.circle,
//             border: Border.all(color: Colors.grey.shade300),
//           ),
//           child: Icon(icon, size: 12, color: Colors.black54),
//         ),
//         const SizedBox(width: 6),
//         Flexible(
//           child: Text(
//             text,
//             style: const TextStyle(fontSize: 12, color: Colors.black87),
//           ),
//         ),
//       ],
//     );
//   }

//   Widget _socialIcon(IconData icon) {
//     return Container(
//       padding: const EdgeInsets.all(8),
//       decoration: BoxDecoration(
//         shape: BoxShape.circle,
//         border: Border.all(color: Colors.grey.shade300),
//       ),
//       child: Icon(icon, size: 14, color: Colors.black87),
//     );
//   }
// }
