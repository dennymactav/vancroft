import 'package:flutter/material.dart';
//import 'package:vancroft/detail.dart';
import 'responsvie.dart';
import 'package:vancroft/utilities/grad.dart';

class ShowCategories extends StatelessWidget {
  final Map<String, dynamic> pages;

  final VoidCallback? onLeadingPressed;

  const ShowCategories({super.key, required this.pages, this.onLeadingPressed});
  @override
  Widget build(BuildContext context) {
    final responsive = ResponsiveSize(context);
    double sizeBoxWidth = responsive.responsiveWidth(200);

    double sizeBoxHeight = responsive.responsiveHeight(40);
    if (responsive.screenWidth > 414) {
      sizeBoxWidth = responsive.responsiveWidth(120);

      sizeBoxHeight = responsive.responsiveHeight(15);
    }

    return GestureDetector(
      onTap: () {
        // Navigator.push(
        //   context,

        //   MaterialPageRoute(builder: (context) => Detail(data: pages)),
        // );
      },
      child: Container(
        width: sizeBoxWidth,
        height: sizeBoxHeight,
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: AppGradients.shadow,
          borderRadius: BorderRadius.circular(24),
          image: DecorationImage(
            image: const AssetImage('assets/image/house.png'),
            fit: BoxFit.cover,
            colorFilter: ColorFilter.mode(
              Colors.black.withOpacity(0.4),
              BlendMode.darken,
            ),
          ),
        ),
        child: Stack(
          //  crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Align(
              alignment: Alignment.topRight,
              child: Icon(Icons.favorite_border, size: 32, color: Colors.white),
            ),

            const SizedBox(height: 16),

            Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                // color: Colors.white,
                child: Text(
                  pages['title'] ?? '',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.amber,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(height: 8),
            // Text(
            //   pages['desc'] ?? '',
            //   style: TextStyle(
            //     fontSize: 18,
            //     color: Colors.grey[600],
            //     fontWeight: FontWeight.w500,
            //   ),
            //   maxLines: 2,
            //   overflow: TextOverflow.ellipsis,
            // ),
            // const SizedBox(height: 12),
            // Text(
            //   pages['price'] ?? '',
            //   style: const TextStyle(
            //     fontSize: 22,
            //     fontWeight: FontWeight.bold,
            //     color: Colors.black,
            //   ),
            //   maxLines: 1,
            //   overflow: TextOverflow.ellipsis,
            // ),
          ],
        ),
      ),
    );
  }
}
