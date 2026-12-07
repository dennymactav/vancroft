import 'package:flutter/material.dart';
import 'package:vancroft/utilities/responsvie.dart';

class Restaurant extends StatelessWidget {
  final List<Map<String, dynamic>> pages;
  final IconData? icon;

  final VoidCallback? onLeadingPressed;

  const Restaurant({
    super.key,
    required this.pages,
    this.icon,
    this.onLeadingPressed,
  });
  @override
  Widget build(BuildContext context) {
    final responsive = ResponsiveSize(context);

    return Container(
      margin: EdgeInsetsDirectional.symmetric(horizontal: 10),
      width: responsive.responsiveWidth(400),
      // height: responsive.responsiveHeight(240),
      child: ListView.builder(
        //scrollDirection: Axis.horizontal,
        shrinkWrap: true,
        physics: NeverScrollableScrollPhysics(),
        itemCount: pages.length,
        itemBuilder: (context, index) {
          return GestureDetector(
            onTap: () {
              // Navigator.push(
              //   context,

              //   MaterialPageRoute(
              //     builder: (context) => Detail(data: pages[index]),
              //   ),
              // );
              //onLeadingPressed;
            },
            child: Container(
              width: responsive.responsiveWidth(300),
              height: responsive.responsiveHeight(200),
              margin: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,

                //  boxShadow: AppGradients.shadow,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: responsive.responsiveWidth(300),
                    height: responsive.responsiveHeight(100),
                    decoration: BoxDecoration(
                      color: const Color.fromARGB(255, 248, 245, 245),
                      //color: Colors.white,
                      //  boxShadow: AppGradients.shadow,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Image.asset(
                      'assets/Category/${pages[index]['image'] ?? ''}',
                    ),
                  ),
                  Container(
                    margin: EdgeInsets.symmetric(horizontal: 20, vertical: 5),
                    alignment: Alignment.centerLeft,
                    //height: responsive.heightPercentage(5),
                    child: Text(
                      pages[index]['title'] ?? '',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'sen',
                      ),
                      textAlign: TextAlign.left,
                    ),
                  ),
                  Container(
                    margin: EdgeInsets.symmetric(horizontal: 20),
                    height: responsive.heightPercentage(5),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        Text(
                          'kompor-rice-cooker-blender',
                          style: TextStyle(
                            color: Colors.grey,
                            fontFamily: 'sen',
                          ),
                        ),
                      ],
                    ),
                  ),

                  // PackageServices(),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
