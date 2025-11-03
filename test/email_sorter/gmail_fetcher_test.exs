defmodule EmailSorter.GmailFetcherTest do
  use ExUnit.Case, async: false

  alias EmailSorter.GmailFetcher

  describe "start_link/1" do
    test "registers the process with the module name" do
      # The GenServer may already be running from the application supervisor
      existing_pid = Process.whereis(EmailSorter.GmailFetcher)

      if existing_pid do
        # Verify it's alive
        assert Process.alive?(existing_pid)
      else
        # If not running, start it
        {:ok, pid} = GmailFetcher.start_link([])
        assert Process.whereis(EmailSorter.GmailFetcher) == pid
        assert Process.alive?(pid)
        # Clean up
        GenServer.stop(pid)
      end
    end

    test "returns already_started if process is already running" do
      # Stop existing process if it exists
      existing_pid = Process.whereis(EmailSorter.GmailFetcher)
      if existing_pid, do: GenServer.stop(existing_pid)

      # Start it
      {:ok, _pid} = GmailFetcher.start_link([])

      # Try to start again - should get already_started error
      assert {:error, {:already_started, _pid}} = GmailFetcher.start_link([])
    end
  end

  # Note: Testing handle_info(:fetch_messages, state) would require:
  # 1. Mocking GmailSync.sync_all_users/0 to avoid actual API calls
  # 2. Or using Process.sleep to wait for the scheduled message (10 minutes)
  # 3. Verifying that schedule_fetch is called again
  #
  # For now, we test the basic GenServer start/registration functionality
end
