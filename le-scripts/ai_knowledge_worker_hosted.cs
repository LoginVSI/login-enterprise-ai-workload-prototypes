// BROWSER:edgechromium
// URL:http://127.0.0.1:5001
using LoginPI.Engine.ScriptBase;
using System.Threading.Tasks;

public class AiKnowledgeWorkerHosted : WebScriptBase
{
    async Task Execute()
    {
        await StartBrowser();
        try
        {
            await NavigateAsync("http://127.0.0.1:5001", "navigate_home");
            await Locator("#provider-banner[data-provider='hosted']", timeout: 5).HoverAsync();

            await RunActivity("#btn-warm-up", "#status-warm-up", "model_cold_start");
            await RunActivity("#btn-run-doc-summary", "#status-doc-summary", "doc_summary_response");
            await RunActivity("#btn-run-csv-analysis", "#status-csv-analysis", "csv_analysis_response");
        }
        finally
        {
            await StopBrowser();
        }
    }

    private async Task RunActivity(string button, string status, string timerName)
    {
        // Only submit from a fresh, idle page. Fast requests can reach a terminal state
        // before the Engine observes "running".
        string idleButton = button + ":enabled:has(+ " + status + "[data-state='idle'])";
        await Locator(idleButton, timeout: 5).HoverAsync();

        StartTimer(timerName);
        try
        {
            await Locator(idleButton, timeout: 5).ClickAsync();
            string done = status + "[data-state='done']";
            await Locator(done + ", " + status + "[data-state='error']", timeout: 150).HoverAsync();
            await Locator(done, timeout: 1).HoverAsync();
            StopTimer(timerName);
        }
        catch
        {
            CancelTimer(timerName);
            CreateEvent(timerName + "_failed", "Activity did not confirm a successful response.");
            throw;
        }
    }
}
