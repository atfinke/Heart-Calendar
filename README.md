# Heart Calendar

Heart Calendar shows your average heart rate during each calendar event. Each bar represents one event. In Week view, swipe across the chart or event list to change weeks, or use the arrows beside the date range. Tap a day to cycle through its events, or tap a row to highlight the event and its bar. Tap the same row again to clear the selection.

## Run the app

Open `Heart Calendar.xcworkspace` in Xcode 27 with the iOS 27 SDK. Choose the **Heart Calendar** scheme and run on an iPhone with iOS 27 or later. The app reads calendar events and heart rate samples on the device. It never edits either store. iOS requires full calendar access to read events.

Each event appears in the period when it starts. Averages use only readings taken during that event. Overlapping events can share readings. The calendar button lets you choose calendars and hide events without readings.

## Try a sample week

1. In a disposable iPhone simulator, run the **Heart Data Mock** scheme and tap **Add Sample Week**. Allow calendar access and heart rate writes for this helper.
2. Run **Heart Calendar** on the same simulator. Allow calendar access and heart rate reads. The past 30 days option on iOS 27 covers the example.
3. Use the calendar button to select the three calendars marked **Sample**. Choose **Week** in the date menu and move back one week.
4. Tap **Tennis** at 135 BPM. The middle bar on the fourth day and the Tennis row should be highlighted. The Avg BPM heading and the other rows stay in place.

The simulator-only helper adds 21 events across all seven days of the previous week and 63 synthetic heart rate readings. The fourth day has Tennis between two other events. The busiest days have four events each. The helper never erases other calendars. Use a fresh simulator to keep the results separate from other samples.

<details>
<summary>Original interface</summary>

<img src="Resources/screenshot.jpeg" alt="Original Heart Calendar event list" width="369">

</details>
