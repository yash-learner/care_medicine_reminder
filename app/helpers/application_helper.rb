module ApplicationHelper
  def format_clock(time)
    time&.strftime("%-I:%M %p") || "—"
  end

  def format_when(time, zone = Time.zone)
    return "—" unless time

    time.in_time_zone(zone).strftime("%d %b %Y, %-I:%M %p")
  end

  def status_class(status)
    {
      "pending" => "bg-amber-50 text-amber-800 ring-amber-200",
      "sent" => "bg-sky-50 text-sky-800 ring-sky-200",
      "taken" => "bg-emerald-50 text-emerald-800 ring-emerald-200",
      "skipped" => "bg-slate-100 text-slate-600 ring-slate-200",
      "missed" => "bg-rose-50 text-rose-800 ring-rose-200",
      "active" => "bg-emerald-50 text-emerald-800 ring-emerald-200"
    }[status.to_s] || "bg-slate-100 text-slate-700 ring-slate-200"
  end

  def nav_link(name, path)
    active = current_page?(path)
    classes = [
      "rounded-lg px-3 py-2 text-sm font-medium transition",
      active ? "bg-teal-700 text-white" : "text-teal-50 hover:bg-teal-700/70"
    ].join(" ")
    link_to name, path, class: classes
  end
end
