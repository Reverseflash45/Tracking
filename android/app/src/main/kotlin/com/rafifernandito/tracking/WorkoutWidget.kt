package com.rafifernandito.tracking

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject
import java.time.LocalDate

/**
 * Widget layar utama: latihan hari ini dari Jadwal mingguan.
 *
 * App mengirim jadwal tujuh hari plus gerakan yang sudah dicentang per tanggal.
 * Hari yang tampil dipilih di sini dari tanggal HP, jadi tetap benar lewat
 * tengah malam walau app belum dibuka.
 */
class WorkoutWidget : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val data = try {
            widgetData.getString(KUNCI_DATA, null)?.let { JSONObject(it) }
        } catch (e: Exception) {
            null
        }

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_workout)
            isi(views, data)
            views.setOnClickPendingIntent(
                R.id.akar,
                HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("tracking://app/workout/jadwal"),
                ),
            )
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    private fun isi(views: RemoteViews, data: JSONObject?) {
        for (i in 0 until MAKS_BARIS) views.setViewVisibility(ID_BARIS[i], View.GONE)
        views.setViewVisibility(R.id.lainnya, View.GONE)
        views.setTextViewText(R.id.progres, "")

        val hariIni = LocalDate.now()
        val hari = data?.optJSONObject("hari")?.optJSONObject(hariIni.dayOfWeek.value.toString())
        if (data == null || hari == null) {
            views.setTextViewText(R.id.hari, "Workout hari ini")
            views.setViewVisibility(R.id.kosong, View.VISIBLE)
            return
        }

        val namaHari = NAMA_HARI[hariIni.dayOfWeek.value - 1]
        views.setTextViewText(R.id.hari, "$namaHari · ${hari.optString("j")}")

        val gerakan = hari.optJSONArray("g")
        if (gerakan == null || gerakan.length() == 0) {
            views.setViewVisibility(R.id.kosong, View.VISIBLE)
            views.setTextViewText(R.id.kosong, "Rest total. Istirahat yang benar juga bagian dari latihan.")
            return
        }
        views.setViewVisibility(R.id.kosong, View.GONE)

        val selesai = mutableSetOf<Int>()
        data.optJSONObject("c")?.optJSONArray(hariIni.toString())?.let {
            for (i in 0 until it.length()) selesai.add(it.getInt(i))
        }
        val total = gerakan.length()
        views.setTextViewText(R.id.progres, "${selesai.count { it < total }}/$total")

        for (i in 0 until minOf(total, MAKS_BARIS)) {
            views.setViewVisibility(ID_BARIS[i], View.VISIBLE)
            views.setTextViewText(ID_JUDUL[i], gerakan.getString(i))
            views.setTextViewText(ID_LABEL[i], if (i in selesai) "Selesai" else "")
        }
        if (total > MAKS_BARIS) {
            views.setViewVisibility(R.id.lainnya, View.VISIBLE)
            views.setTextViewText(R.id.lainnya, "+${total - MAKS_BARIS} gerakan lagi")
        }
    }

    companion object {
        /** Sama dengan `kKunciWidgetWorkout` di sisi Dart. */
        private const val KUNCI_DATA = "workout_widget"

        private const val MAKS_BARIS = 5

        private val NAMA_HARI = arrayOf("Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu", "Minggu")

        private val ID_BARIS = intArrayOf(R.id.baris0, R.id.baris1, R.id.baris2, R.id.baris3, R.id.baris4)
        private val ID_JUDUL = intArrayOf(R.id.judul0, R.id.judul1, R.id.judul2, R.id.judul3, R.id.judul4)
        private val ID_LABEL = intArrayOf(R.id.label0, R.id.label1, R.id.label2, R.id.label3, R.id.label4)
    }
}
