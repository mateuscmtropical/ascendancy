param([string]$log, [string]$stop)
# Quem mais usa o processador, e a que velocidade ele anda, a cada 5 s.
$last = @{}
while (-not (Test-Path $stop)) {
	$rows = @()
	foreach ($p in Get-Process) {
		if ($null -ne $p.CPU) {
			if ($last.ContainsKey($p.Id) -and $p.Name -notlike 'Godot*') {
				$rows += [pscustomobject]@{ n = $p.Name; c = ($p.CPU - $last[$p.Id]) / 5 }
			}
			$last[$p.Id] = $p.CPU
		}
	}
	$sum = ($rows | Measure-Object c -Sum).Sum
	$top = ($rows | Sort-Object c -Descending | Select-Object -First 3 | ForEach-Object { '{0} {1:n1}' -f $_.n, $_.c }) -join ', '
	$info = Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -Filter "Name='_Total'"
	$gpu = (nvidia-smi --query-gpu=temperature.gpu,clocks.gr,power.draw --format=csv,noheader,nounits)
	$bat = (Get-CimInstance Win32_Battery).BatteryStatus
	Add-Content -Path $log -Encoding utf8 -Value ('{0:HH:mm:ss} others={1:n2} perf={2} util={3} gpu={4} bat={5} | {6}' -f (Get-Date), $sum, $info.PercentProcessorPerformance, $info.PercentProcessorUtility, $gpu, $bat, $top)
	Start-Sleep 5
}
