defmodule MiniDiscord.Client do

  @cle Application.compile_env(:client, :key, nil)

  @doc """
  Point d'entrée principal du client.
  host : ip ou nom de domaine du serveur
  port : entier ex: 4040
  """
  def start(host, port) do
    connect_with_retry(host, port, 1)
  end

  defp connect_with_retry(host, port, attempt) do
    host_charlist = if is_binary(host), do: String.to_charlist(host), else: host

    case :gen_tcp.connect(host_charlist, port, [:binary, packet: :line, active: false]) do
      {:ok, socket} ->
        rencontre(socket)
        receiver = Task.async(fn -> receive_loop(socket, host, port) end)
        sender = Task.async(fn -> send_loop(socket) end)
        Task.await(receiver, :infinity)
        Task.await(sender, :infinity)

      {:error, reason} ->
        IO.puts("Tentative #{attempt} échouée : #{reason}")
        :timer.sleep(2000)
        connect_with_retry(host, port, attempt + 1)
    end
  end

  defp rencontre(socket) do
    case :gen_tcp.recv(socket, 0) do
      {:ok, msg} -> IO.puts(:erlang.iolist_to_binary(msg))
      {:error, r} -> IO.puts("Erreur de connexion : #{r}")
    end

    pseudo = IO.gets("Entrez votre pseudo : ") |> String.trim()
    :gen_tcp.send(socket, pseudo <> "\n")

    case :gen_tcp.recv(socket, 0) do
      {:ok, msg} -> IO.puts(:erlang.iolist_to_binary(msg))
      {:error, r} -> IO.puts("Erreur lors de la lecture du serveur : #{r}")
    end

    salon = IO.gets("Entrez le nom du salon : ") |> String.trim()
    :gen_tcp.send(socket, salon <> "\n")

    case :gen_tcp.recv(socket, 0) do
      {:ok, msg} -> IO.puts(:erlang.iolist_to_binary(msg))
      {:error, r} -> IO.puts("Erreur lors de la lecture du serveur : #{r}")
    end
  end

  defp receive_loop(socket, host, port) do
    case :gen_tcp.recv(socket, 0) do
      {:ok, msg} ->
        if @cle && byte_size(msg) >= 16 do
          <<iv::binary-size(16), msg_chiffre::binary>> = msg
          dechiffre =
            try do
              :crypto.crypto_one_time(:aes_256_ctr, @cle, iv, msg_chiffre, false)
            rescue
              _ -> msg
            end

          case :unicode.characters_to_binary(dechiffre, :utf8, :utf8) do
            bin when is_binary(bin) -> IO.puts(bin)
            _ -> IO.puts("Message non déchiffrable")
          end

        else
          case :unicode.characters_to_binary(msg, :utf8, :utf8) do
            bin when is_binary(bin) -> IO.puts(bin)
            _ -> IO.puts("Message non déchiffrable")
          end
        end

        receive_loop(socket, host, port)

      {:error, reason} ->
        IO.puts("\nConnexion perdue : #{reason}, reconnexion...")
        :gen_tcp.close(socket)
        connect_with_retry(host, port, 1)
    end
  end

  defp send_loop(socket) do
    message = IO.gets("") |> String.trim()

    case valider_message(message) do
      {:ok, msg} ->
        if @cle do
          iv = :crypto.strong_rand_bytes(16)
          msg_c = :crypto.crypto_one_time(:aes_256_ctr, @cle, iv, msg <> "\n", true)
          :gen_tcp.send(socket, iv <> msg_c)

        else
          :gen_tcp.send(socket, msg <> "\n")
        end

      {:error, err} ->
        IO.puts("Erreur: #{err}")
    end

    send_loop(socket)
  end

  defp valider_message(msg) do
    cond do
      String.trim(msg) == "" ->
        {:error, "Message vide"}
      String.length(msg) > 500 ->
        {:error, "Message trop long (max 500 chars)"}
      String.match?(msg, ~r/[\\?<>]/) ->
        {:error, "Message contient des caractères interdits (\\ ? < > ...)"}
      true ->
        {:ok, msg}
    end
  end

end
