import 'package:material_ui/material_ui.dart';

import '../data/refresh.dart';
import 'events.dart';

class Sources extends StatelessWidget {
  const Sources(this.feed, {super.key});
  final Feed feed;

  @override
  Widget build(BuildContext context) {
    final day = feed.day;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Sources and credits',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          Text(
            feed.visible ? feed.status : 'Earthquakes off',
            style: const TextStyle(color: mint),
          ),
          if (feed.sample)
            const Text(
              'These three invented locations and magnitudes demonstrate the controls offline.',
            )
          else ...[
            const Text(
              'Observed earthquakes · USGS Earthquake Hazards Program',
            ),
            if (day != null) ...[
              Text('Published  ${utc(day.generated)}'),
              Text('Fetched  ${utc(day.fetched)}'),
            ],
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.pop(context, !feed.sample),
            child: Text(feed.sample ? 'Use USGS data' : 'Use sample data'),
          ),
          const Divider(height: 32),
          const Text(
            'Red markers show magnitude 4.5 or greater. Amber covers smaller or unknown magnitudes. A white ring marks your selection.',
          ),
          const SizedBox(height: 16),
          const Text(
            'USGS · Worldwide, past day',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text(
            'Reports can be revised. Coverage varies by region. This is not an alert service. USGS-produced data are in the US public domain.',
          ),
          const SizedBox(height: 10),
          const Text(
            'The app checks about once a minute while visible. A failed refresh or a feed older than five minutes is marked stale. Saved reports are hidden after 24 hours.',
          ),
          const Divider(height: 32),
          const Text(
            'Natural Earth · Public domain map\nCesiumJS · Apache 2.0\n'
            'Satellite imagery · NASA EOSDIS GIBS Blue Marble\n'
            'Terrain · Re:Earth Terrain, Mapterhorn (CC BY 4.0), EGM2008 (NGA)\n'
            'Helsinki 3D · © City of Helsinki 2017, CC BY 4.0. Local subset with a simplified tile index.\n'
            'Live aircraft · adsb.lol, Open Database License 1.0. Only with a connected service.',
            style: TextStyle(color: secondary),
          ),
          const SelectableText(
            'https://creativecommons.org/licenses/by/4.0/\nhttps://hri.fi/data/en_GB/dataset/helsingin-3d-kaupunkimalli\nhttps://mapterhorn.com/\nhttps://www.adsb.lol/\nhttps://opendatacommons.org/licenses/odbl/1-0/',
          ),
          TextButton(
            onPressed: () => showLicensePage(
              context: context,
              applicationName: 'Gods Dart View',
            ),
            child: const Text('Software licenses'),
          ),
        ],
      ),
    );
  }
}
