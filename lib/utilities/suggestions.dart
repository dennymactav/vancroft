import 'dart:async';
import 'package:flutter/material.dart';
import 'package:vancroft/utilities/grad.dart';
import 'package:vancroft/utilities/responsvie.dart';

class Suggestions extends StatefulWidget {
  const Suggestions({super.key});

  @override
  State<Suggestions> createState() => _SuggestionsState();
}

class _SuggestionsState extends State<Suggestions> {
  final PageController _pageController = PageController();
  Timer? _timer;
  final int _start = 10; // Initial countdown value in seconds

  void startTimer() {
    const oneSec = Duration(seconds: 3);
    _timer = Timer.periodic(oneSec, (Timer timer) {
      if (_start == 0) {
      } else {}
    });
  }

  /*

  image1.png
image2..png
image3.png
image4.png
  Free delivery offers
Get all your loved foods in one once place, you just place the orer we do the rest
*/
  List<Map<String, dynamic>> pages = [
    {"title": 'Oxone', "desc": "starting", "image": 'oxone.png', "price": "88"},
    {
      "title": 'Rinnai',
      "desc": "starting",
      "image": 'rinnai.png',
      "price": "88",
    },

    {
      "title": 'Cosmos',
      "desc": "starting",
      "image": 'cosmos.png',
      "price": "889",
    },
    {
      "title": 'Free delivery offers',
      "desc": "starting",
      "image": 'image4.png',
      "price": "988",
    },
  ];

  List<Map<String, dynamic>> items = [
    {
      "title": 'Miyako 1',
      "desc": "starting",
      "image": 'miyako.jpg',
      "price": "88",
    },
    {
      "title": 'Miyako 8',
      "desc": "starting",
      "image": 'miyako1.jpg',
      "price": "88",
    },

    {
      "title": 'Miyako  Rice Cooker',
      "desc": "starting",
      "image": 'miyako2.jpg',
      "price": "889",
    },
    {
      "title": 'Miyako 888',
      "desc": "starting",
      "image": 'miyako2.jpg',
      "price": "988",
    },
    {
      "title": 'Cosmos1',
      "desc": "starting",
      "image": 'cosmos1.jpg',
      "price": "988",
    },
    {
      "title": 'Cosmos2',
      "desc": "starting",
      "image": 'cosmos2.jpg',
      "price": "988",
    },
  ];

  @override
  void dispose() {
    _timer?.cancel(); // Cancel the timer to prevent memory leaks
    _pageController.dispose();
    super.dispose();
  }

  int curPage = 0;

  void filterProducts(String text) {}

  Widget autocomplete() {
    return Autocomplete<Map<String, dynamic>>(
      optionsBuilder: (TextEditingValue textEditingValue) {
        if (textEditingValue.text.isEmpty) return const Iterable.empty();
        return items.where(
          (item) => item['title'].toLowerCase().contains(
            textEditingValue.text.toLowerCase(),
          ),
        );
      },
      displayStringForOption: (Map user) => user['title'],
      fieldViewBuilder:
          (context, textEditingController, focusNode, onFieldSubmitted) {
            return Container(
              margin: EdgeInsets.symmetric(horizontal: 20),
              //  height: 60,
              // decoration: BoxDecoration(
              //   color: Color.fromRGBO(246, 246, 246, 1),
              //   borderRadius: BorderRadius.circular(10.0),
              //   border: BoxBorder.all(
              //     color: const Color.fromARGB(255, 235, 232, 232),
              //   ),
              // ),
              // Ensure blur stays inside border
              child: TextFormField(
                controller: textEditingController,
                focusNode: focusNode,
                decoration: InputDecoration(
                  contentPadding: EdgeInsets.symmetric(
                    vertical: 20.0,
                    horizontal: 12.0,
                  ),
                  filled: true,
                  fillColor: Color.fromRGBO(
                    246,
                    246,
                    246,
                    1,
                  ), // Adjust transparency

                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(5.0),
                    borderSide: const BorderSide(
                      color: Color.fromARGB(255, 246, 246, 246),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderSide: const BorderSide(
                      color: Color.fromARGB(255, 246, 246, 246),
                    ),
                    borderRadius: BorderRadius.circular(10.0),
                  ),
                  errorBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.red, width: 1.0),
                  ),

                  focusedBorder: OutlineInputBorder(
                    borderSide: const BorderSide(
                      color: Color.fromRGBO(206, 202, 202, 1),
                      width: 1.0,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  focusedErrorBorder: const OutlineInputBorder(
                    borderSide: BorderSide(
                      color: Color.fromARGB(255, 172, 167, 167),
                      width: 1.0,
                    ),
                  ),
                  errorStyle: const TextStyle(
                    color: Color.fromARGB(255, 196, 35, 10),
                    fontSize: 10,
                    wordSpacing: 2.0,
                  ),
                  prefixIcon: textEditingController.text.isNotEmpty
                      ? GestureDetector(
                          onTap: () {
                            setState(() {
                              textEditingController.clear();
                            });
                          },
                          child: Icon(Icons.clear_outlined, color: Colors.grey),
                        )
                      : Icon(Icons.search, color: Colors.grey),

                  hintText: 'search..Dishes Restaurant',
                  hintStyle: const TextStyle(
                    fontSize: 12.0,
                    color: Color.fromARGB(255, 158, 157, 157),
                  ),
                ),
              ),
            );
          },
      onSelected: (Map user) {
        if (!mounted) return;

        // setState(() {
        //   //  fetchDetailProduct(data['No']);

        //   user['price'] = user[param_price];

        //   getDetailProducts(user);
        //   initControllers();
        //   // sendPostRequest({});
        //   //  dataNew
        //   // dataNew = data;
        //   // dataNew['no'] = data['key'].toString();
        //   // no.text = data['key'].toString();
        //   //sendPostRequest({});
        // });
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Material(
          child: ListView.builder(
            itemCount: options.length,
            itemBuilder: (context, index) {
              Map<String, dynamic> user = options.elementAt(index);
              return ListTile(
                title: Text('${user['title']}'),
                subtitle: Text('${user['desc']}'),
                onTap: () => onSelected(user),
              );
            },
          ),
        );
      },
    );
  }

  Widget categories() {
    final responsive = ResponsiveSize(context);
    return Container(
      margin: EdgeInsetsDirectional.symmetric(horizontal: 10),
      width: responsive.responsiveWidth(300),
      height: responsive.responsiveHeight(140),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: pages.length,
        itemBuilder: (context, index) {
          return GestureDetector(
            onTap: () {
              //onLeadingPressed;
            },
            child: Container(
              width: responsive.responsiveWidth(120),
              height: responsive.responsiveHeight(38),
              margin: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: AppGradients.shadow,

                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: responsive.responsiveWidth(80),
                    height: responsive.responsiveHeight(80),
                    child: Image.asset(
                      'assets/Category/${pages[index]['image' ?? '']}',
                    ),
                  ),
                  Container(
                    margin: EdgeInsets.symmetric(horizontal: 20),
                    alignment: Alignment.centerLeft,
                    //height: responsive.heightPercentage(5),
                    child: Text(
                      pages[index]['title' ?? ''],
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.left,
                    ),
                  ),
                  Container(
                    margin: EdgeInsets.symmetric(horizontal: 20),
                    height: responsive.heightPercentage(5),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(pages[index]['desc' ?? '']),
                        Text(pages[index]['price' ?? '']),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget personalInfo() {
    final responsive = ResponsiveSize(context);
    return InkWell(
      child: Container(
        // width: responsive.responsiveWidth(120),
        height: responsive.responsiveHeight(50),
        margin: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,

          //  boxShadow: AppGradients.shadow,
          // borderRadius: BorderRadius.circular(20),
          border: Border(
            bottom: BorderSide(
              color: const Color.fromARGB(255, 221, 220, 220), // Border color
              width: 1.0, // Border width
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              margin: EdgeInsets.symmetric(horizontal: 10),
              height: responsive.responsiveHeight(49),
              width: responsive.screenWidth,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: responsive.responsiveWidth(40),
                    height: responsive.responsiveHeight(40),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle),
                    child: Image.asset('assets/image/thomas.JPG'),
                  ),

                  Container(
                    margin: EdgeInsets.symmetric(horizontal: 10),
                    height: responsive.responsiveHeight(40),
                    width: responsive.screenWidth * 0.25,
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // SizedBox(height: responsive.responsiveWidth(20)),
                        SizedBox(
                          height: responsive.responsiveHeight(18),
                          child: Text(
                            'Denny',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),

                        SizedBox(
                          height: responsive.responsiveHeight(18),
                          child: Text(
                            'I love Fast food',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            //   Divider(height: 1.0),
          ],
        ),
      ),
    );
  }

  Widget restaurant() {
    final responsive = ResponsiveSize(context);
    return Container(
      margin: EdgeInsetsDirectional.symmetric(horizontal: 10),
      width: responsive.responsiveWidth(300),
      height: responsive.responsiveHeight(140),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: pages.length,
        itemBuilder: (context, index) {
          return GestureDetector(
            onTap: () {
              //onLeadingPressed;
            },
            child: Container(
              width: responsive.responsiveWidth(120),
              height: responsive.responsiveHeight(38),
              margin: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: AppGradients.shadow,

                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: responsive.responsiveWidth(80),
                    height: responsive.responsiveHeight(80),
                    child: Image.asset(
                      'assets/Category/${pages[index]['image' ?? '']}',
                    ),
                  ),
                  Container(
                    margin: EdgeInsets.symmetric(horizontal: 20),
                    alignment: Alignment.centerLeft,
                    //height: responsive.heightPercentage(5),
                    child: Text(
                      pages[index]['title' ?? ''],
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.left,
                    ),
                  ),
                  Container(
                    margin: EdgeInsets.symmetric(horizontal: 20),
                    height: responsive.heightPercentage(5),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(pages[index]['desc' ?? '']),
                        Text(pages[index]['price' ?? '']),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget menuSection(
    String title,
    String subtitle,
    VoidCallback? onPressed, {
    IconData? icon,
  }) {
    return Container(
      height: 30,
      width: MediaQuery.sizeOf(context).width - 10,
      margin: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: TextStyle(fontSize: 20)),

          GestureDetector(
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.05,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(subtitle, style: TextStyle(fontSize: 20)),
                  Icon(icon, size: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final responsive = ResponsiveSize(context);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Text(''),
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.grey.shade100,
          ),
          child: Image.asset('assets/image/icon.png'),
        ),
        // leadingIcon: 'icon.png',
        actions: [
          SizedBox(
            height: responsive.responsiveHeight(50),
            child: Column(
              children: [
                SizedBox(
                  width: responsive.widthPercentage(80),
                  child: Text(
                    'deliver to'.toUpperCase(),
                    style: TextStyle(color: Colors.orange),
                  ),
                ),
                GestureDetector(
                  child: ClipRRect(
                    //  width: responsive.widthPercentage(50),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        Text('Shelby Company Limited '),
                        Icon(Icons.arrow_drop_down_sharp),
                        SizedBox(width: responsive.screenWidth * 0.4),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: SizedBox(
          //height: responsive.screenHeight,
          child: Column(
            //   mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                width: responsive.responsiveWidth(300),
                child: Row(
                  children: [
                    Text('Hey Shelby', style: TextStyle(fontSize: 15)),
                    SizedBox(width: responsive.responsiveWidth(10)),
                    Text(
                      'Good afternoon!',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
              autocomplete(),
              SizedBox(height: responsive.responsiveHeight(20)),
              menuSection('Recent Keywords', '', () {}),
              SizedBox(height: responsive.responsiveHeight(20)),

              menuSection('Suggested Products', '', () {}),

              //RecentKey(pages: pages),
              menuSection('Popular Items', '', () {}),

              // SizedBox(
              //   child: GridView.builder(
              //     shrinkWrap: true, // ✅ Let it size itself
              //     physics: NeverScrollableScrollPhysics(),
              //     gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              //       crossAxisCount: 2, // Number of columns
              //       mainAxisSpacing: 10,
              //       crossAxisSpacing: 10,
              //       childAspectRatio: aspecRat, // Width / Height ratio
              //     ),
              //     itemCount: items.length,
              //     itemBuilder: (context, index) {
              //       return ShowCategories(pages: items[index]);
              //     },
              //   ),
              // ),
              // // Restaurant(pages: items),

              //  Categories(items: pages),
            ],
          ),
        ),
      ),
      //bottomNavigationBar:
    );
  }
}
