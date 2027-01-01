#!/usr/bin/env python3
"""Scrub a database COPY before backup/clone publication; never pass a live DB."""
import argparse
import json
import pathlib

TABLES = json.loads((pathlib.Path(__file__).with_name("feed-raw-tables.json")).read_text())

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--pg-flags', action='store_true')
    args = parser.parse_args()
    if args.pg_flags:
        for table in TABLES + ['feed_state', 'topic_rank_schedule']:
            print(f'--exclude-table-data=public.{table}')
    else:
        parser.error('specify --pg-flags')
