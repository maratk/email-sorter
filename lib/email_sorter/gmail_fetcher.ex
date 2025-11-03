defmodule EmailSorter.GmailFetcher do
  @moduledoc """
  GenServer that periodically fetches Gmail messages for all users.
  Runs every 10 minutes.
  """

  use GenServer
  require Logger

  alias EmailSorter.GmailSync

  @interval_seconds 1
  @interval_ms @interval_seconds * 1000

  # Client API

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  # Server callbacks

  @impl true
  def init(_) do
    Logger.info("GmailFetcher started")
    schedule_fetch()
    {:ok, %{}}
  end

  @impl true
  def handle_info(:fetch_messages, state) do
    Logger.info("Starting scheduled Gmail message fetch")
    GmailSync.sync_all_users()
    schedule_fetch()
    {:noreply, state}
  end

  # Private functions

  defp schedule_fetch do
    Process.send_after(self(), :fetch_messages, @interval_ms)
  end
end
