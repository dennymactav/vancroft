import 'package:flutter/material.dart';
import 'package:vancroft/utilities/responsvie.dart';
import 'package:vancroft/utilities/appClient.dart';
import 'package:vancroft/utilities/grad.dart';

final api = ApiClient();

class Categories extends StatelessWidget {
  final List<Map<String, dynamic>> pages;

  final VoidCallback? onLeadingPressed;

  const Categories({super.key, required this.pages, this.onLeadingPressed});

  Future<Map<String, dynamic>> fetchCustDetail(String query) async {
    try {
      final response = await api.get(
        '/api/v1/customer/list/detail/?searchKey=$query&list?skip=0&limit=500',
      );

      final data = response.data['data'];

      return data[0];
      // return userList;

      // If wrapped in a key like 'results', use: response.data['results']
      // return [];
    } catch (e) {
      // print('API Error: $e');

      return {};
    }
  }

  @override
  Widget build(BuildContext context) {
    final responsive = ResponsiveSize(context);
    double sizeImage = responsive.responsiveWidth(90);
    if (responsive.screenWidth > 414) {
      sizeImage = responsive.responsiveHeight(88);
    }

    return Container(
      margin: EdgeInsetsDirectional.symmetric(horizontal: 10),
      width: responsive.screenWidth,
      height: responsive.responsiveHeight(150),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: pages.length,
        physics: BouncingScrollPhysics(),
        itemBuilder: (context, index) {
          return GestureDetector(
            onTap: () {
              final customerNo = pages[index]['No'] ?? '';
              if (customerNo.isEmpty) {
                // Customer No is missing
                return;
              }
              // final dat = await fetchCustDetail(customerNo);
              // final dat = await fetchCustDetail(pages[index]['No']);

              // Navigator.push(
              //   context,

              //   MaterialPageRoute(builder: (context) => DetailCust(data: dat)),
              // );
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

                // border: BoxBorder.fromBorderSide()
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: sizeImage,
                    height: sizeImage,
                    child: Image.asset(
                      'assets/Category/shop.png',
                      fit: BoxFit.fill,
                    ),
                  ),
                  Container(
                    margin: EdgeInsets.symmetric(horizontal: 20),
                    alignment: Alignment.centerLeft,
                    //height: responsive.heightPercentage(5),
                    child: Text(
                      pages[index]['Name'] ?? '',
                      overflow: TextOverflow.ellipsis,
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
                        Text(
                          pages[index]['No'] ?? '',
                          overflow: TextOverflow.ellipsis,
                        ),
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
}
